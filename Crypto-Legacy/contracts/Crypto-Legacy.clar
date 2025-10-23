;; CryptoLegacy - Automated Digital Asset Distribution
;; A smart contract for distributing cryptocurrency and digital assets to heirs

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-already-exists (err u103))
(define-constant err-invalid-heir (err u104))
(define-constant err-not-verified (err u105))
(define-constant err-too-early (err u106))
(define-constant err-already-claimed (err u107))
(define-constant err-no-balance (err u108))

;; Data Variables
(define-data-var verifier-address principal contract-owner)
(define-data-var inactivity-period uint u52560) ;; ~1 year in blocks (10 min blocks)

;; Data Maps
(define-map legacies
    principal ;; owner address
    {
        last-activity: uint,
        is-verified-deceased: bool,
        verification-block: uint,
        total-heirs: uint
    }
)

(define-map heirs
    {owner: principal, heir: principal}
    {
        percentage: uint, ;; out of 100
        has-claimed: bool
    }
)

(define-map legacy-balances
    principal ;; owner address
    uint ;; STX balance locked
)

;; Read-only functions
(define-read-only (get-legacy (owner principal))
    (map-get? legacies owner)
)

(define-read-only (get-heir-info (owner principal) (heir principal))
    (map-get? heirs {owner: owner, heir: heir})
)

(define-read-only (get-legacy-balance (owner principal))
    (default-to u0 (map-get? legacy-balances owner))
)

(define-read-only (get-verifier)
    (var-get verifier-address)
)

(define-read-only (get-inactivity-period)
    (var-get inactivity-period)
)

(define-read-only (is-claimable (owner principal))
    (let (
        (legacy (unwrap! (map-get? legacies owner) false))
    )
    (or
        (get is-verified-deceased legacy)
        (> (- stacks-block-height (get last-activity legacy)) (var-get inactivity-period))
    ))
)

;; Private functions
(define-private (calculate-heir-amount (total-balance uint) (percentage uint))
    (/ (* total-balance percentage) u100)
)

;; Public functions

;; Initialize a legacy plan
(define-public (create-legacy)
    (let (
        (sender tx-sender)
    )
    (asserts! (is-none (map-get? legacies sender)) err-already-exists)
    (map-set legacies sender {
        last-activity: stacks-block-height,
        is-verified-deceased: false,
        verification-block: u0,
        total-heirs: u0
    })
    (ok true))
)

;; Add an heir with inheritance percentage
(define-public (add-heir (heir principal) (percentage uint))
    (let (
        (sender tx-sender)
        (legacy (unwrap! (map-get? legacies sender) err-not-found))
        (current-total (get total-heirs legacy))
    )
    (asserts! (<= percentage u100) err-invalid-heir)
    (asserts! (is-none (map-get? heirs {owner: sender, heir: heir})) err-already-exists)
    
    (map-set heirs {owner: sender, heir: heir} {
        percentage: percentage,
        has-claimed: false
    })
    
    (map-set legacies sender (merge legacy {
        total-heirs: (+ current-total u1)
    }))
    (ok true))
)

;; Deposit STX into legacy
(define-public (deposit-stx (amount uint))
    (let (
        (sender tx-sender)
        (legacy (unwrap! (map-get? legacies sender) err-not-found))
        (current-balance (default-to u0 (map-get? legacy-balances sender)))
    )
    (try! (stx-transfer? amount sender (as-contract tx-sender)))
    (map-set legacy-balances sender (+ current-balance amount))
    (map-set legacies sender (merge legacy {
        last-activity: stacks-block-height
    }))
    (ok true))
)

;; Update activity (proof of life)
(define-public (update-activity)
    (let (
        (sender tx-sender)
        (legacy (unwrap! (map-get? legacies sender) err-not-found))
    )
    (map-set legacies sender (merge legacy {
        last-activity: stacks-block-height,
        is-verified-deceased: false
    }))
    (ok true))
)

;; Verify death or incapacitation (only by verifier)
(define-public (verify-deceased (owner principal))
    (let (
        (legacy (unwrap! (map-get? legacies owner) err-not-found))
    )
    (asserts! (is-eq tx-sender (var-get verifier-address)) err-unauthorized)
    (map-set legacies owner (merge legacy {
        is-verified-deceased: true,
        verification-block: stacks-block-height
    }))
    (ok true))
)

;; Heir claims their inheritance
(define-public (claim-inheritance (owner principal))
    (let (
        (sender tx-sender)
        (legacy (unwrap! (map-get? legacies owner) err-not-found))
        (heir-info (unwrap! (map-get? heirs {owner: owner, heir: sender}) err-unauthorized))
        (total-balance (unwrap! (map-get? legacy-balances owner) err-no-balance))
        (heir-amount (calculate-heir-amount total-balance (get percentage heir-info)))
    )
    ;; Check if claimable
    (asserts! (is-claimable owner) err-not-verified)
    
    ;; Check if not already claimed
    (asserts! (not (get has-claimed heir-info)) err-already-claimed)
    
    ;; Check if there's balance
    (asserts! (> heir-amount u0) err-no-balance)
    
    ;; Transfer STX to heir
    (try! (as-contract (stx-transfer? heir-amount tx-sender sender)))
    
    ;; Update heir status
    (map-set heirs {owner: owner, heir: sender} (merge heir-info {
        has-claimed: true
    }))
    
    ;; Update legacy balance
    (map-set legacy-balances owner (- total-balance heir-amount))
    
    (ok heir-amount))
)

;; Remove an heir (only by legacy owner)
(define-public (remove-heir (heir principal))
    (let (
        (sender tx-sender)
        (legacy (unwrap! (map-get? legacies sender) err-not-found))
        (heir-info (unwrap! (map-get? heirs {owner: sender, heir: heir}) err-not-found))
    )
    (asserts! (not (get has-claimed heir-info)) err-already-claimed)
    (map-delete heirs {owner: sender, heir: heir})
    (map-set legacies sender (merge legacy {
        total-heirs: (- (get total-heirs legacy) u1),
        last-activity: stacks-block-height
    }))
    (ok true))
)

;; Withdraw STX (only by legacy owner if not deceased)
(define-public (withdraw-stx (amount uint))
    (let (
        (sender tx-sender)
        (legacy (unwrap! (map-get? legacies sender) err-not-found))
        (current-balance (unwrap! (map-get? legacy-balances sender) err-no-balance))
    )
    (asserts! (not (get is-verified-deceased legacy)) err-unauthorized)
    (asserts! (>= current-balance amount) err-no-balance)
    
    (try! (as-contract (stx-transfer? amount tx-sender sender)))
    (map-set legacy-balances sender (- current-balance amount))
    (map-set legacies sender (merge legacy {
        last-activity: stacks-block-height
    }))
    (ok true))
)

;; Admin: Update verifier address
(define-public (set-verifier (new-verifier principal))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (var-set verifier-address new-verifier)
        (ok true))
)

;; Admin: Update inactivity period
(define-public (set-inactivity-period (new-period uint))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (var-set inactivity-period new-period)
        (ok true))
)