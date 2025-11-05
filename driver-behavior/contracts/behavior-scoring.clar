;; Driver Behavior Scoring Smart Contract
;; Tracks and scores driver behavior with rewards and penalties

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-registered (err u101))
(define-constant err-already-registered (err u102))
(define-constant err-invalid-score (err u103))
(define-constant err-insufficient-balance (err u104))
(define-constant err-invalid-amount (err u105))
(define-constant err-unauthorized (err u106))

;; Score thresholds
(define-constant excellent-threshold u90)
(define-constant good-threshold u70)
(define-constant poor-threshold u50)

;; Data Variables
(define-data-var total-drivers uint u0)
(define-data-var reward-pool uint u0)
(define-data-var base-reward uint u100)

;; Data Maps
(define-map drivers
    principal
    {
        score: uint,
        total-trips: uint,
        violations: uint,
        safe-trips: uint,
        registered-at: uint,
        last-update: uint,
        is-active: bool,
        total-rewards: uint
    }
)

(define-map trip-records
    {driver: principal, trip-id: uint}
    {
        score: uint,
        distance: uint,
        timestamp: uint,
        violations: (list 10 (string-ascii 50))
    }
)

(define-map authorized-assessors principal bool)

;; Authorization Functions
(define-public (add-assessor (assessor principal))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (asserts! (not (is-eq assessor contract-owner)) err-invalid-amount)
        (ok (map-set authorized-assessors assessor true))
    )
)

(define-public (remove-assessor (assessor principal))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (asserts! (not (is-eq assessor contract-owner)) err-invalid-amount)
        (ok (map-delete authorized-assessors assessor))
    )
)

(define-read-only (is-authorized (caller principal))
    (or (is-eq caller contract-owner)
        (default-to false (map-get? authorized-assessors caller)))
)

;; Registration
(define-public (register-driver)
    (let ((caller tx-sender))
        (asserts! (is-none (map-get? drivers caller)) err-already-registered)
        (map-set drivers caller {
            score: u100,
            total-trips: u0,
            violations: u0,
            safe-trips: u0,
            registered-at: block-height,
            last-update: block-height,
            is-active: true,
            total-rewards: u0
        })
        (var-set total-drivers (+ (var-get total-drivers) u1))
        (ok true)
    )
)

(define-public (deactivate-driver (driver principal))
    (let ((driver-data (unwrap! (map-get? drivers driver) err-not-registered)))
        (asserts! (is-authorized tx-sender) err-unauthorized)
        (ok (map-set drivers driver (merge driver-data {is-active: false})))
    )
)

;; Core Scoring Functions
(define-public (record-trip 
    (driver principal) 
    (trip-id uint) 
    (trip-score uint) 
    (distance uint)
    (violations-list (list 10 (string-ascii 50))))
    (let (
        (driver-data (unwrap! (map-get? drivers driver) err-not-registered))
        (violation-count (len violations-list))
        (new-total-trips (+ (get total-trips driver-data) u1))
        (new-violations (+ (get violations driver-data) violation-count))
        (new-safe-trips (if (is-eq violation-count u0) 
            (+ (get safe-trips driver-data) u1) 
            (get safe-trips driver-data)))
        (current-score (get score driver-data))
        (new-score (calculate-new-score current-score trip-score new-total-trips))
    )
        (asserts! (is-authorized tx-sender) err-unauthorized)
        (asserts! (get is-active driver-data) err-not-registered)
        (asserts! (and (>= trip-score u0) (<= trip-score u100)) err-invalid-score)
        
        (map-set trip-records {driver: driver, trip-id: trip-id} {
            score: trip-score,
            distance: distance,
            timestamp: block-height,
            violations: violations-list
        })
        
        (map-set drivers driver (merge driver-data {
            score: new-score,
            total-trips: new-total-trips,
            violations: new-violations,
            safe-trips: new-safe-trips,
            last-update: block-height
        }))
        
        (ok new-score)
    )
)

(define-private (calculate-new-score (current-score uint) (trip-score uint) (total-trips uint))
    (let (
        (weight-current (* current-score (- total-trips u1)))
        (total-weight (+ weight-current trip-score))
        (new-average (/ total-weight total-trips))
    )
        (if (> new-average u100) u100 new-average)
    )
)

(define-public (adjust-score (driver principal) (adjustment int))
    (let (
        (driver-data (unwrap! (map-get? drivers driver) err-not-registered))
        (current-score (get score driver-data))
        (new-score-int (+ (to-int current-score) adjustment))
        (new-score (if (< new-score-int 0) 
            u0 
            (if (> new-score-int 100) 
                u100 
                (to-uint new-score-int))))
    )
        (asserts! (is-authorized tx-sender) err-unauthorized)
        (ok (map-set drivers driver (merge driver-data {
            score: new-score,
            last-update: block-height
        })))
    )
)

;; Reward System
(define-public (fund-reward-pool (amount uint))
    (begin
        (asserts! (> amount u0) err-invalid-amount)
        (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
        (var-set reward-pool (+ (var-get reward-pool) amount))
        (ok true)
    )
)

(define-public (claim-reward)
    (let (
        (caller tx-sender)
        (driver-data (unwrap! (map-get? drivers caller) err-not-registered))
        (score (get score driver-data))
        (reward-amount (calculate-reward score))
    )
        (asserts! (get is-active driver-data) err-not-registered)
        (asserts! (>= score excellent-threshold) err-invalid-score)
        (asserts! (>= (var-get reward-pool) reward-amount) err-insufficient-balance)
        
        (try! (as-contract (stx-transfer? reward-amount tx-sender caller)))
        (var-set reward-pool (- (var-get reward-pool) reward-amount))
        
        (map-set drivers caller (merge driver-data {
            total-rewards: (+ (get total-rewards driver-data) reward-amount)
        }))
        
        (ok reward-amount)
    )
)

(define-private (calculate-reward (score uint))
    (let ((base (var-get base-reward)))
        (if (>= score u95)
            (* base u3)
            (if (>= score excellent-threshold)
                (* base u2)
                base
            )
        )
    )
)

;; Read-only Functions
(define-read-only (get-driver-info (driver principal))
    (ok (unwrap! (map-get? drivers driver) err-not-registered))
)

(define-read-only (get-trip-record (driver principal) (trip-id uint))
    (ok (map-get? trip-records {driver: driver, trip-id: trip-id}))
)

(define-read-only (get-driver-rating (driver principal))
    (let ((driver-data (unwrap! (map-get? drivers driver) err-not-registered))
          (score (get score driver-data)))
        (ok (if (>= score excellent-threshold)
            "EXCELLENT"
            (if (>= score good-threshold)
                "GOOD"
                (if (>= score poor-threshold)
                    "AVERAGE"
                    "POOR"
                )
            )
        ))
    )
)

(define-read-only (get-total-drivers)
    (ok (var-get total-drivers))
)

(define-read-only (get-reward-pool-balance)
    (ok (var-get reward-pool))
)

(define-read-only (get-contract-stats)
    (ok {
        total-drivers: (var-get total-drivers),
        reward-pool: (var-get reward-pool),
        base-reward: (var-get base-reward)
    })
)

;; Admin Functions
(define-public (set-base-reward (amount uint))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (asserts! (> amount u0) err-invalid-amount)
        (ok (var-set base-reward amount))
    )
)

(define-public (emergency-withdraw (amount uint) (recipient principal))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (asserts! (<= amount (var-get reward-pool)) err-insufficient-balance)
        (try! (as-contract (stx-transfer? amount tx-sender recipient)))
        (var-set reward-pool (- (var-get reward-pool) amount))
        (ok true)
    )
)