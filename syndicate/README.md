# Prize Syndicate

A Clarity smart contract for managing group lottery pools with automated prize distribution and transparent participant tracking.

## Overview

Prize Syndicate enables groups to pool their resources for lottery participation, with automated equal distribution of any winnings. Perfect for office pools, community syndicates, and group betting scenarios where fairness and transparency are essential.

## Features

- **Democratic Pool Creation**: Anyone can create a lottery pool
- **Flexible Configuration**: Custom entry fees, participant limits, and draw deadlines
- **Automated Tracking**: Real-time participant and contribution monitoring
- **Equal Distribution**: Fair, equal share distribution among all participants
- **Multi-Pool Support**: Users can join up to 20 concurrent pools
- **Transparent Lifecycle**: Clear pool status transitions from creation to completion
- **Claim-Based Withdrawal**: Participants actively claim their shares

## Use Cases

- **Office Lottery Pools**: Colleagues chip in for weekly lottery tickets
- **Sports Betting Syndicates**: Groups pool funds for sports betting
- **Community Raffles**: Neighborhood lottery participation groups
- **Charity Prize Draws**: Shared ticket purchases with distributed winnings
- **Gaming Tournaments**: Prize pool management for competitive events
- **Investment Clubs**: Group participation in prize-based opportunities

## Pool Lifecycle

```
1. OPEN → Pool accepting participants
         ↓
2. CLOSED → Draw deadline reached or pool full
         ↓
3. DRAWN → Prize declared by admin
         ↓
4. COMPLETED → All shares claimed
```

## Contract Functions

### Public Functions

#### `create-pool`
Creates a new lottery pool with specified parameters.

**Parameters:**
- `entry-fee` (uint): Cost to join the pool (in micro-units)
- `max-participants` (uint): Maximum members (2-100)
- `duration` (uint): Blocks until draw deadline

**Returns:** Pool ID (uint)

**Example:**
```clarity
;; Create pool: 1000 token entry, max 20 people, draws in ~1 week
(contract-call? .prize-syndicate create-pool
    u1000000     ;; 1000 tokens entry fee
    u20          ;; max 20 participants
    u1008        ;; ~1 week duration
)
```

#### `join-pool`
Join an existing open lottery pool.

**Parameters:**
- `pool-id` (uint): The pool to join

**Returns:** Success boolean

**Restrictions:** Pool must be open, user hasn't joined yet, pool not full

**Example:**
```clarity
;; Join pool #0
(contract-call? .prize-syndicate join-pool u0)
```

#### `close-pool`
Closes a pool after the draw deadline has passed.

**Parameters:**
- `pool-id` (uint): The pool to close

**Returns:** Success boolean

**Restrictions:** Only pool creator or contract owner, after draw deadline

#### `declare-prize`
Declares the prize amount won by the pool (if any).

**Parameters:**
- `pool-id` (uint): The pool that won
- `prize-amount` (uint): Total prize won

**Returns:** Success boolean

**Restrictions:** Only contract owner, pool must be closed

**Example:**
```clarity
;; Declare 10,000 token prize for pool #0
(contract-call? .prize-syndicate declare-prize u0 u10000000)
```

#### `claim-share`
Allows participants to claim their equal share of the prize.

**Parameters:**
- `pool-id` (uint): The pool to claim from

**Returns:** Share amount (uint)

**Restrictions:** Must be participant, prize declared, not already claimed

**Example:**
```clarity
;; Claim your share from pool #0
(contract-call? .prize-syndicate claim-share u0)
```

### Read-Only Functions

#### `get-pool-info`
Retrieves complete information about a pool.

**Parameters:**
- `pool-id` (uint)

**Returns:** Pool object
```clarity
{
    creator: principal,
    entry-fee: uint,
    max-participants: uint,
    current-participants: uint,
    total-collected: uint,
    prize-amount: uint,
    status: uint,
    created-at: uint,
    draw-block: uint
}
```

#### `get-participant-info`
Gets details about a specific participant in a pool.

**Parameters:**
- `pool-id` (uint)
- `participant` (principal)

**Returns:** Participant object
```clarity
{
    joined-at: uint,
    contribution: uint,
    claimed: bool
}
```

#### `get-user-pools`
Lists all pools a user has joined.

**Parameters:**
- `user` (principal)

**Returns:** List of pool IDs (up to 20)

#### `get-pool-members`
Lists all participants in a pool.

**Parameters:**
- `pool-id` (uint)

**Returns:** List of principals (up to 100)

#### `calculate-potential-share`
Calculates what each participant would receive if prize were distributed now.

**Parameters:**
- `pool-id` (uint)

**Returns:** Share amount per participant (uint)

## Pool Status Codes

| Code | Status | Description |
|------|--------|-------------|
| u1 | OPEN | Accepting new participants |
| u2 | CLOSED | Draw deadline passed, awaiting prize declaration |
| u3 | DRAWN | Prize declared, participants can claim |
| u4 | COMPLETED | All shares claimed |

## Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u300 | err-owner-only | Only owner/creator can perform action |
| u301 | err-not-found | Pool doesn't exist |
| u302 | err-pool-closed | Pool is not accepting participants |
| u303 | err-pool-active | Pool still open/not ready for action |
| u304 | err-already-joined | User already joined this pool |
| u305 | err-insufficient-payment | Entry fee not met |
| u306 | err-max-participants | Pool is full |
| u307 | err-not-participant | User not in this pool |
| u308 | err-already-claimed | Share already claimed |
| u309 | err-no-prize | No prize to distribute |

## Example Workflow

### Creating and Managing a Pool

```clarity
;; 1. Alice creates a pool for 10 people, 500 tokens each
(contract-call? .prize-syndicate create-pool u500000000 u10 u2016)
;; Returns: (ok u0)  <- Pool ID is 0

;; 2. Bob joins the pool
(contract-call? .prize-syndicate join-pool u0)
;; Returns: (ok true)

;; 3. 8 more people join...

;; 4. Check pool status
(contract-call? .prize-syndicate get-pool-info u0)
;; Shows: current-participants: u10, total-collected: u5000000000

;; 5. After draw deadline, Alice closes the pool
(contract-call? .prize-syndicate close-pool u0)

;; 6. Pool wins! Admin declares 20,000 token prize
(contract-call? .prize-syndicate declare-prize u0 u20000000000)

;; 7. Each participant claims their share
(contract-call? .prize-syndicate claim-share u0)
;; Returns: (ok u2000000000)  <- 2,000 tokens each (20,000 ÷ 10)
```

### Checking Your Pools

```clarity
;; Get all pools you've joined
(contract-call? .prize-syndicate get-user-pools tx-sender)
;; Returns: (some [u0, u3, u7])

;; Check if you've claimed from pool 0
(contract-call? .prize-syndicate get-participant-info u0 tx-sender)
;; Returns: { joined-at: u1000, contribution: u500000000, claimed: true }

;; Calculate potential winnings
(contract-call? .prize-syndicate calculate-potential-share u0)
;; Returns: (ok u2000000000)
```

## Prize Distribution Formula

```
Individual Share = Total Prize Amount ÷ Number of Participants

Example:
- 15 participants in pool
- Pool wins 30,000 tokens
- Each person gets: 30,000 ÷ 15 = 2,000 tokens
```

## Security Considerations

- **No Double Claiming**: Participants can only claim once per pool
- **Equal Distribution**: All participants receive exactly the same share
- **Creator Control**: Only pool creator can close their pool
- **Admin Verification**: Only contract owner declares prizes (acts as oracle)
- **Status Enforcement**: Actions only allowed in appropriate pool states
- **Participant Limits**: Maximum 100 participants per pool to prevent gas issues
- **Join Protection**: Can't join same pool twice or join closed pools

## Integration Tips

### Building a Pool Aggregator

```clarity
;; Check user's pools and calculate total potential winnings
(define-read-only (get-user-total-potential (user principal))
    (match (contract-call? .prize-syndicate get-user-pools user)
        pools (fold + (map calculate-pool-share pools) u0)
        u0
    )
)
```

### Automated Prize Declaration

In a production system, you'd typically integrate with:
- Chainlink oracles for lottery results
- Off-chain lottery API verification
- Multi-sig admin wallets for prize declaration
- Event monitoring for automatic claims

## Limitations

- Requires trusted admin to declare prizes (oracle problem)
- No automatic prize verification (would need oracle integration)
- Entry fees are tracked but not held (would need escrow in production)
- No refund mechanism if pool doesn't win
- Maximum 100 participants per pool
- Maximum 20 pools per user

## Future Enhancements

- **Escrow Integration**: Hold funds in contract until distribution
- **Oracle Integration**: Automated prize verification
- **Partial Claims**: Claim share in multiple transactions
- **Pool Templates**: Pre-configured pools for popular lotteries
- **Referral System**: Rewards for bringing new participants
- **Pool Merging**: Combine small pools
- **Weighted Shares**: Different contribution amounts per participant
- **Commission System**: Small fee for pool creators/contract

## Disclaimer

This contract is for educational and recreational purposes. Gambling laws vary by jurisdiction. Users are responsible for ensuring their use complies with local regulations.