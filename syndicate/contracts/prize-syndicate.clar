;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u300))
(define-constant err-not-found (err u301))
(define-constant err-pool-closed (err u302))
(define-constant err-pool-active (err u303))
(define-constant err-already-joined (err u304))
(define-constant err-insufficient-payment (err u305))
(define-constant err-max-participants (err u306))
(define-constant err-not-participant (err u307))
(define-constant err-already-claimed (err u308))
(define-constant err-no-prize (err u309))

;; Data Variables
(define-data-var pool-nonce uint u0)

;; Pool Status
(define-constant status-open u1)
(define-constant status-closed u2)
(define-constant status-drawn u3)
(define-constant status-completed u4)

;; Data Maps
(define-map lottery-pools
    uint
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
)

(define-map pool-participants
    { pool-id: uint, participant: principal }
    {
        joined-at: uint,
        contribution: uint,
        claimed: bool
    }
)

(define-map participant-pools
    principal
    (list 20 uint)
)

(define-map pool-member-list
    uint
    (list 100 principal)
)

;; Private Functions
(define-private (is-pool-open (pool-id uint))
    (match (map-get? lottery-pools pool-id)
        pool (is-eq (get status pool) status-open)
        false
    )
)

;; Public Functions
(define-public (create-pool (entry-fee uint) (max-participants uint) (duration uint))
    (let
        (
            (pool-id (var-get pool-nonce))
        )
        (asserts! (> entry-fee u0) err-insufficient-payment)
        (asserts! (and (> max-participants u1) (<= max-participants u100)) err-max-participants)
        
        (map-set lottery-pools pool-id
            {
                creator: tx-sender,
                entry-fee: entry-fee,
                max-participants: max-participants,
                current-participants: u0,
                total-collected: u0,
                prize-amount: u0,
                status: status-open,
                created-at: stacks-block-height,
                draw-block: (+ stacks-block-height duration)
            }
        )
        
        (var-set pool-nonce (+ pool-id u1))
        (ok pool-id)
    )
)

(define-public (join-pool (pool-id uint))
    (let
        (
            (pool (unwrap! (map-get? lottery-pools pool-id) err-not-found))
            (participant-key { pool-id: pool-id, participant: tx-sender })
            (user-pools (default-to (list) (map-get? participant-pools tx-sender)))
            (members (default-to (list) (map-get? pool-member-list pool-id)))
        )
        (asserts! (is-pool-open pool-id) err-pool-closed)
        (asserts! (is-none (map-get? pool-participants participant-key)) err-already-joined)
        (asserts! (< (get current-participants pool) (get max-participants pool)) err-max-participants)
        
        (map-set pool-participants participant-key
            {
                joined-at: stacks-block-height,
                contribution: (get entry-fee pool),
                claimed: false
            }
        )
        
        (map-set lottery-pools pool-id
            (merge pool 
                {
                    current-participants: (+ (get current-participants pool) u1),
                    total-collected: (+ (get total-collected pool) (get entry-fee pool))
                }
            )
        )
        
        (map-set participant-pools tx-sender (unwrap-panic (as-max-len? (append user-pools pool-id) u20)))
        (map-set pool-member-list pool-id (unwrap-panic (as-max-len? (append members tx-sender) u100)))
        (ok true)
    )
)

(define-public (close-pool (pool-id uint))
    (let
        (
            (pool (unwrap! (map-get? lottery-pools pool-id) err-not-found))
        )
        (asserts! (or (is-eq tx-sender (get creator pool)) (is-eq tx-sender contract-owner)) err-owner-only)
        (asserts! (is-eq (get status pool) status-open) err-pool-closed)
        (asserts! (>= stacks-block-height (get draw-block pool)) err-pool-active)
        
        (map-set lottery-pools pool-id (merge pool { status: status-closed }))
        (ok true)
    )
)

(define-public (declare-prize (pool-id uint) (prize-amount uint))
    (let
        (
            (pool (unwrap! (map-get? lottery-pools pool-id) err-not-found))
        )
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (asserts! (is-eq (get status pool) status-closed) err-pool-active)
        
        (map-set lottery-pools pool-id 
            (merge pool { prize-amount: prize-amount, status: status-drawn })
        )
        (ok true)
    )
)

(define-public (claim-share (pool-id uint))
    (let
        (
            (pool (unwrap! (map-get? lottery-pools pool-id) err-not-found))
            (participant-key { pool-id: pool-id, participant: tx-sender })
            (participant-data (unwrap! (map-get? pool-participants participant-key) err-not-participant))
            (share-amount (/ (get prize-amount pool) (get current-participants pool)))
        )
        (asserts! (is-eq (get status pool) status-drawn) err-pool-active)
        (asserts! (not (get claimed participant-data)) err-already-claimed)
        (asserts! (> (get prize-amount pool) u0) err-no-prize)
        
        (map-set pool-participants participant-key (merge participant-data { claimed: true }))
        (ok share-amount)
    )
)

;; Read-only Functions
(define-read-only (get-pool-info (pool-id uint))
    (map-get? lottery-pools pool-id)
)

(define-read-only (get-participant-info (pool-id uint) (participant principal))
    (map-get? pool-participants { pool-id: pool-id, participant: participant })
)

(define-read-only (get-user-pools (user principal))
    (map-get? participant-pools user)
)

(define-read-only (get-pool-members (pool-id uint))
    (map-get? pool-member-list pool-id)
)

(define-read-only (calculate-potential-share (pool-id uint))
    (match (map-get? lottery-pools pool-id)
        pool 
            (if (> (get current-participants pool) u0)
                (ok (/ (get total-collected pool) (get current-participants pool)))
                (ok u0)
            )
        (err err-not-found)
    )
)
