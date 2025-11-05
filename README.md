# Driver Behavior Scoring Smart Contract

A comprehensive Clarity smart contract for tracking and rewarding driver behavior on the Stacks blockchain. This contract enables transparent, immutable recording of driver performance with an integrated reward system.

## Overview

This contract manages a driver scoring system where authorized assessors can record trip data, track violations, and drivers can earn rewards for excellent behavior. All scores are calculated using weighted averages to provide fair, historical performance tracking.

## Features

### 🚗 Driver Management
- **Registration**: Drivers start with a perfect score of 100
- **Activity Tracking**: Monitor total trips, violations, and safe trips
- **Status Management**: Activate/deactivate driver accounts
- **Historical Data**: Track registration time and last update

### 📊 Scoring System
- **Score Range**: 0-100 scale
- **Weighted Calculation**: New scores are computed as weighted averages of all trips
- **Manual Adjustments**: Authorized users can adjust scores by ±100 points
- **Rating Tiers**:
  - **EXCELLENT**: 90+ points
  - **GOOD**: 70-89 points
  - **AVERAGE**: 50-69 points
  - **POOR**: Below 50 points

### 🚦 Trip Recording
- Record individual trip scores (0-100)
- Track distance traveled per trip
- Log up to 10 violations per trip with descriptions
- Timestamp each trip with block height
- Prevent duplicate trip IDs

### 🎁 Reward System
- **Funding**: Anyone can fund the reward pool with STX
- **Tiered Rewards**:
  - 95+ score: 3× base reward
  - 90-94 score: 2× base reward
  - Below 90: Not eligible
- **Claim Process**: Drivers with excellent scores can claim rewards directly
- **Tracking**: Total lifetime rewards tracked per driver

### 🔐 Authorization System
- **Contract Owner**: Full administrative control
- **Authorized Assessors**: Can record trips and adjust scores
- **Access Control**: Prevents unauthorized score manipulation

## Contract Functions

### Public Functions

#### Driver Operations
```clarity
(register-driver)
```
Register as a new driver with initial score of 100.

```clarity
(claim-reward)
```
Claim rewards if score ≥ 90 (excellent tier).

#### Administrative Functions
```clarity
(add-assessor (assessor principal))
```
Add an authorized assessor (owner only).

```clarity
(remove-assessor (assessor principal))
```
Remove an authorized assessor (owner only).

```clarity
(deactivate-driver (driver principal))
```
Deactivate a driver account (authorized users only).

```clarity
(record-trip (driver principal) (trip-id uint) (trip-score uint) (distance uint) (violations-list (list 10 (string-ascii 50))))
```
Record a trip with score, distance, and violations (authorized users only).

```clarity
(adjust-score (driver principal) (adjustment int))
```
Manually adjust a driver's score by ±100 points (authorized users only).

```clarity
(fund-reward-pool (amount uint))
```
Add STX tokens to the reward pool.

```clarity
(set-base-reward (amount uint))
```
Set the base reward amount (owner only).

```clarity
(emergency-withdraw (amount uint) (recipient principal))
```
Emergency withdrawal from reward pool (owner only).

### Read-Only Functions

```clarity
(get-driver-info (driver principal))
```
Returns complete driver profile including score, trips, violations, and rewards.

```clarity
(get-trip-record (driver principal) (trip-id uint))
```
Returns details of a specific trip.

```clarity
(get-driver-rating (driver principal))
```
Returns text rating: "EXCELLENT", "GOOD", "AVERAGE", or "POOR".

```clarity
(get-total-drivers)
```
Returns total number of registered drivers.

```clarity
(get-reward-pool-balance)
```
Returns current STX balance in reward pool.

```clarity
(get-contract-stats)
```
Returns overall contract statistics.

```clarity
(is-authorized (caller principal))
```
Check if a principal is authorized to record trips.

## Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u100 | err-owner-only | Action requires contract owner |
| u101 | err-not-registered | Driver not found |
| u102 | err-already-registered | Driver or trip already exists |
| u103 | err-invalid-score | Score out of valid range |
| u104 | err-insufficient-balance | Not enough funds in pool |
| u105 | err-invalid-amount | Invalid amount provided |
| u106 | err-unauthorized | Caller not authorized |

## Usage Examples

### Register as a Driver
```clarity
(contract-call? .driver-scoring register-driver)
```

### Record a Trip (Assessor)
```clarity
(contract-call? .driver-scoring record-trip 
    'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM
    u1
    u85
    u150
    (list "speeding" "harsh-braking"))
```

### Claim Reward (Driver with 90+ score)
```clarity
(contract-call? .driver-scoring claim-reward)
```

### Fund the Reward Pool
```clarity
(contract-call? .driver-scoring fund-reward-pool u10000)
```

## Security Features

- ✅ Owner-only administrative functions
- ✅ Authorization system for assessors
- ✅ Input validation on all parameters
- ✅ Prevention of duplicate trip records
- ✅ Score bounds checking (0-100)
- ✅ Active status verification
- ✅ Protection against self-deactivation

## Deployment

1. Deploy contract to Stacks blockchain
2. Owner adds authorized assessors using `add-assessor`
3. Fund reward pool using `fund-reward-pool`
4. Drivers register using `register-driver`
5. Assessors record trips using `record-trip`
6. Drivers claim rewards when eligible
