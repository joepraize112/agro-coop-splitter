;; title: revenue-splitter
;; version: 1.0.0
;; summary: Automated profit distribution system for agricultural cooperatives
;; description: Manages member shares, revenue deposits, and proportional profit distribution

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-invalid-amount (err u103))
(define-constant err-insufficient-balance (err u104))
(define-constant err-invalid-share (err u105))
(define-constant err-unauthorized (err u106))
(define-constant err-not-active (err u107))
(define-constant err-invalid-member (err u108))
(define-constant err-shares-exceed-limit (err u109))
(define-constant err-no-earnings (err u110))
(define-constant err-transfer-failed (err u111))
(define-constant err-not-initialized (err u112))

(define-constant max-share-basis-points u10000)
(define-constant min-share-amount u1)

;; Data Variables
(define-data-var cooperative-admin principal contract-owner)
(define-data-var total-members uint u0)
(define-data-var total-revenue-deposited uint u0)
(define-data-var total-revenue-distributed uint u0)
(define-data-var total-shares-allocated uint u0)
(define-data-var distribution-round uint u0)
(define-data-var cooperative-initialized bool false)
(define-data-var pending-revenue-pool uint u0)
(define-data-var last-distribution-block uint u0)

;; Data Maps
(define-map members
  principal
  {
    shares: uint,
    total-claimed: uint,
    pending-earnings: uint,
    joined-at-block: uint,
    active: bool,
    last-claim-round: uint
  }
)

(define-map distribution-records
  uint
  {
    amount-distributed: uint,
    timestamp: uint,
    total-members: uint
  }
)

(define-map member-distribution-history
  { member: principal, round: uint }
  {
    amount: uint,
    claimed: bool
  }
)

;; Private Functions
(define-private (is-admin (caller principal))
  (is-eq caller (var-get cooperative-admin))
)

(define-private (calculate-member-share (member-shares uint) (total-amount uint))
  (let
    (
      (total-allocated (var-get total-shares-allocated))
    )
    (if (is-eq total-allocated u0)
      u0
      (/ (* member-shares total-amount) total-allocated)
    )
  )
)

(define-private (validate-shares (shares uint))
  (and
    (>= shares min-share-amount)
    (<= shares max-share-basis-points)
  )
)

(define-private (update-member-earnings (member principal) (amount uint))
  (match (map-get? members member)
    member-data
      (begin
        (map-set members member
          (merge member-data {
            pending-earnings: (+ (get pending-earnings member-data) amount)
          })
        )
        (ok true)
      )
    (err err-not-found)
  )
)

;; Public Functions
(define-public (initialize-cooperative (admin principal))
  (begin
    (asserts! (not (var-get cooperative-initialized)) err-already-exists)
    (asserts! (is-admin tx-sender) err-owner-only)
    (var-set cooperative-admin admin)
    (var-set cooperative-initialized true)
    (ok true)
  )
)

(define-public (add-member (member principal) (shares uint))
  (begin
    (asserts! (var-get cooperative-initialized) err-not-initialized)
    (asserts! (is-admin tx-sender) err-owner-only)
    (asserts! (is-none (map-get? members member)) err-already-exists)
    (asserts! (validate-shares shares) err-invalid-share)
    (asserts! (<= (+ (var-get total-shares-allocated) shares) max-share-basis-points) err-shares-exceed-limit)
    
    (map-set members member {
      shares: shares,
      total-claimed: u0,
      pending-earnings: u0,
      joined-at-block: burn-block-height,
      active: true,
      last-claim-round: u0
    })
    
    (var-set total-members (+ (var-get total-members) u1))
    (var-set total-shares-allocated (+ (var-get total-shares-allocated) shares))
    (ok true)
  )
)

(define-public (update-member-shares (member principal) (new-shares uint))
  (begin
    (asserts! (var-get cooperative-initialized) err-not-initialized)
    (asserts! (is-admin tx-sender) err-owner-only)
    (asserts! (validate-shares new-shares) err-invalid-share)
    
    (match (map-get? members member)
      member-data
        (let
          (
            (old-shares (get shares member-data))
            (shares-diff (if (> new-shares old-shares)
                          (- new-shares old-shares)
                          (- old-shares new-shares)))
            (new-total (if (> new-shares old-shares)
                        (+ (var-get total-shares-allocated) shares-diff)
                        (- (var-get total-shares-allocated) shares-diff)))
          )
          (asserts! (<= new-total max-share-basis-points) err-shares-exceed-limit)
          (map-set members member (merge member-data { shares: new-shares }))
          (var-set total-shares-allocated new-total)
          (ok true)
        )
      err-not-found
    )
  )
)

(define-public (remove-member (member principal))
  (begin
    (asserts! (var-get cooperative-initialized) err-not-initialized)
    (asserts! (is-admin tx-sender) err-owner-only)
    
    (match (map-get? members member)
      member-data
        (begin
          (asserts! (get active member-data) err-not-active)
          (map-set members member (merge member-data { active: false }))
          (var-set total-members (- (var-get total-members) u1))
          (var-set total-shares-allocated (- (var-get total-shares-allocated) (get shares member-data)))
          (ok true)
        )
      err-not-found
    )
  )
)

(define-public (deposit-revenue (amount uint))
  (begin
    (asserts! (var-get cooperative-initialized) err-not-initialized)
    (asserts! (> amount u0) err-invalid-amount)
    
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
    
    (var-set total-revenue-deposited (+ (var-get total-revenue-deposited) amount))
    (var-set pending-revenue-pool (+ (var-get pending-revenue-pool) amount))
    (ok true)
  )
)

(define-public (distribute-profits)
  (begin
    (asserts! (var-get cooperative-initialized) err-not-initialized)
    (asserts! (is-admin tx-sender) err-owner-only)
    (asserts! (> (var-get pending-revenue-pool) u0) err-invalid-amount)
    (asserts! (> (var-get total-members) u0) err-invalid-amount)
    
    (let
      (
        (pool-amount (var-get pending-revenue-pool))
        (current-round (+ (var-get distribution-round) u1))
      )
      (var-set distribution-round current-round)
      (var-set last-distribution-block burn-block-height)
      
      (map-set distribution-records current-round {
        amount-distributed: pool-amount,
        timestamp: burn-block-height,
        total-members: (var-get total-members)
      })
      
      (var-set total-revenue-distributed (+ (var-get total-revenue-distributed) pool-amount))
      (var-set pending-revenue-pool u0)
      (ok current-round)
    )
  )
)

(define-public (claim-earnings)
  (let
    (
      (member tx-sender)
    )
    (match (map-get? members member)
      member-data
        (let
          (
            (pending (get pending-earnings member-data))
          )
          (asserts! (get active member-data) err-not-active)
          (asserts! (> pending u0) err-no-earnings)
          
          (try! (as-contract (stx-transfer? pending tx-sender member)))
          
          (map-set members member (merge member-data {
            total-claimed: (+ (get total-claimed member-data) pending),
            pending-earnings: u0
          }))
          
          (ok pending)
        )
      err-invalid-member
    )
  )
)

;; Read-Only Functions
(define-read-only (get-member-info (member principal))
  (map-get? members member)
)

(define-read-only (get-cooperative-stats)
  {
    total-members: (var-get total-members),
    total-revenue-deposited: (var-get total-revenue-deposited),
    total-revenue-distributed: (var-get total-revenue-distributed),
    pending-revenue-pool: (var-get pending-revenue-pool),
    total-shares-allocated: (var-get total-shares-allocated),
    current-distribution-round: (var-get distribution-round),
    admin: (var-get cooperative-admin)
  }
)

(define-read-only (get-distribution-record (round uint))
  (map-get? distribution-records round)
)

(define-read-only (calculate-member-allocation (member principal) (amount uint))
  (match (map-get? members member)
    member-data
      (ok (calculate-member-share (get shares member-data) amount))
    err-not-found
  )
)

(define-read-only (get-pending-revenue)
  (var-get pending-revenue-pool)
)

(define-read-only (is-member-active (member principal))
  (match (map-get? members member)
    member-data (ok (get active member-data))
    err-not-found
  )
)

(define-public (allocate-to-member (member principal))
  (begin
    (asserts! (var-get cooperative-initialized) err-not-initialized)
    (asserts! (is-admin tx-sender) err-owner-only)
    
    (match (map-get? members member)
      member-data
        (let
          (
            (member-shares (get shares member-data))
            (current-round (var-get distribution-round))
          )
          (match (map-get? distribution-records current-round)
            dist-record
              (let
                (
                  (round-amount (get amount-distributed dist-record))
                  (member-allocation (calculate-member-share member-shares round-amount))
                )
                (asserts! (get active member-data) err-not-active)
                (map-set members member (merge member-data {
                  pending-earnings: (+ (get pending-earnings member-data) member-allocation),
                  last-claim-round: current-round
                }))
                (ok member-allocation)
              )
            err-not-found
          )
        )
      err-not-found
    )
  )
)

(define-read-only (get-member-pending-for-round (member principal) (round uint))
  (match (map-get? members member)
    member-data
      (match (map-get? distribution-records round)
        dist-record
          (ok (calculate-member-share (get shares member-data) (get amount-distributed dist-record)))
        err-not-found
      )
    err-not-found
  )
)

