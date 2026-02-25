;; PredictionMarket - Decentralized Event Betting & Outcome Trading
;; Constant-product market maker for binary prediction markets

;; Constants
(define-constant market-orchestrator tx-sender)
(define-constant err-unauthorized (err u300))
(define-constant err-paused (err u301))
(define-constant err-insufficient-liquidity (err u302))
(define-constant err-invalid-value (err u303))
(define-constant err-slippage-exceeded (err u304))
(define-constant err-zero-amount (err u305))
(define-constant err-market-exists (err u306))
(define-constant err-market-not-found (err u307))
(define-constant err-insufficient-balance (err u308))

(define-constant scaling-factor u1000)
(define-constant trading-fee u3) ;; 0.3% fee per trade

;; State Variables
(define-data-var market-id-counter uint u0)

;; Storage Maps
(define-map prediction-markets
  { market-id: uint }
  {
    outcome-yes: principal,
    outcome-no: principal,
    reserve-yes: uint,
    reserve-no: uint,
    liquidity-tokens: uint
  }
)

(define-map liquidity-stakes
  { market-id: uint, provider: principal }
  { token-balance: uint }
)

(define-map market-catalog
  { orchestrator: principal, outcome-yes: principal, outcome-no: principal }
  { market-id: uint }
)

;; Read-only Functions

(define-read-only (get-market (market-id uint))
  (map-get? prediction-markets { market-id: market-id })
)

(define-read-only (get-liquidity-stake (market-id uint) (provider principal))
  (default-to
    { token-balance: u0 }
    (map-get? liquidity-stakes { market-id: market-id, provider: provider })
  )
)

(define-read-only (lookup-market (outcome-yes principal) (outcome-no principal))
  (map-get? market-catalog { orchestrator: market-orchestrator, outcome-yes: outcome-yes, outcome-no: outcome-no })
)

(define-read-only (calculate-trade-output (amount-in uint) (reserve-in uint) (reserve-out uint))
  (let
    (
      (amount-in-with-fee (- (* amount-in (- scaling-factor trading-fee)) u0))
      (numerator (* amount-in-with-fee reserve-out))
      (denominator-value (+ (* reserve-in scaling-factor) amount-in-with-fee))
    )
    (ok (/ numerator denominator-value))
  )
)

(define-read-only (estimate-trade (market-id uint) (token-in principal) (amount-in uint))
  (let
    (
      (market (unwrap! (get-market market-id) err-market-not-found))
      (outcome-yes (get outcome-yes market))
      (outcome-no (get outcome-no market))
      (reserve-yes (get reserve-yes market))
      (reserve-no (get reserve-no market))
    )
    (if (is-eq token-in outcome-yes)
      (calculate-trade-output amount-in reserve-yes reserve-no)
      (if (is-eq token-in outcome-no)
        (calculate-trade-output amount-in reserve-no reserve-yes)
        err-market-not-found
      )
    )
  )
)

;; Helper Functions

(define-private (min-val (x uint) (y uint))
  (if (< x y) x y)
)

;; Public Functions

(define-public (create-market (outcome-yes principal) (outcome-no principal) (initial-yes uint) (initial-no uint))
  (let
    (
      (market-id (var-get market-id-counter))
      (initial-liquidity (sqrti (* initial-yes initial-no)))
    )
    (asserts! (> initial-yes u0) err-zero-amount)
    (asserts! (> initial-no u0) err-zero-amount)
    (asserts! (is-none (lookup-market outcome-yes outcome-no)) err-market-exists)

    ;; Store market state
    (map-set prediction-markets
      { market-id: market-id }
      {
        outcome-yes: outcome-yes,
        outcome-no: outcome-no,
        reserve-yes: initial-yes,
        reserve-no: initial-no,
        liquidity-tokens: initial-liquidity
      }
    )

    ;; Register market
    (map-set market-catalog
      { orchestrator: market-orchestrator, outcome-yes: outcome-yes, outcome-no: outcome-no }
      { market-id: market-id }
    )

    ;; Credit initial liquidity tokens
    (map-set liquidity-stakes
      { market-id: market-id, provider: tx-sender }
      { token-balance: initial-liquidity }
    )

    ;; Advance counter
    (var-set market-id-counter (+ market-id u1))

    (ok market-id)
  )
)

(define-public (provide-liquidity (market-id uint) (amount-yes uint) (amount-no uint) (min-liquidity uint))
  (let
    (
      (market (unwrap! (get-market market-id) err-market-not-found))
      (reserve-yes (get reserve-yes market))
      (reserve-no (get reserve-no market))
      (liquidity-tokens (get liquidity-tokens market))
      (tokens-minted (min-val
        (/ (* amount-yes liquidity-tokens) reserve-yes)
        (/ (* amount-no liquidity-tokens) reserve-no)
      ))
      (current-balance (get token-balance (get-liquidity-stake market-id tx-sender)))
    )
    (asserts! (> amount-yes u0) err-zero-amount)
    (asserts! (> amount-no u0) err-zero-amount)
    (asserts! (>= tokens-minted min-liquidity) err-slippage-exceeded)

    ;; Update reserves
    (map-set prediction-markets
      { market-id: market-id }
      (merge market {
        reserve-yes: (+ reserve-yes amount-yes),
        reserve-no: (+ reserve-no amount-no),
        liquidity-tokens: (+ liquidity-tokens tokens-minted)
      })
    )

    ;; Update liquidity stake
    (map-set liquidity-stakes
      { market-id: market-id, provider: tx-sender }
      { token-balance: (+ current-balance tokens-minted) }
    )

    (ok tokens-minted)
  )
)

(define-public (withdraw-liquidity (market-id uint) (tokens-burned uint) (min-yes uint) (min-no uint))
  (let
    (
      (market (unwrap! (get-market market-id) err-market-not-found))
      (reserve-yes (get reserve-yes market))
      (reserve-no (get reserve-no market))
      (liquidity-tokens (get liquidity-tokens market))
      (current-balance (get token-balance (get-liquidity-stake market-id tx-sender)))
      (redeemed-yes (/ (* tokens-burned reserve-yes) liquidity-tokens))
      (redeemed-no (/ (* tokens-burned reserve-no) liquidity-tokens))
    )
    (asserts! (> tokens-burned u0) err-zero-amount)
    (asserts! (>= current-balance tokens-burned) err-insufficient-balance)
    (asserts! (>= redeemed-yes min-yes) err-slippage-exceeded)
    (asserts! (>= redeemed-no min-no) err-slippage-exceeded)

    ;; Update reserves
    (map-set prediction-markets
      { market-id: market-id }
      (merge market {
        reserve-yes: (- reserve-yes redeemed-yes),
        reserve-no: (- reserve-no redeemed-no),
        liquidity-tokens: (- liquidity-tokens tokens-burned)
      })
    )

    ;; Update liquidity stake
    (map-set liquidity-stakes
      { market-id: market-id, provider: tx-sender }
      { token-balance: (- current-balance tokens-burned) }
    )

    (ok { redeemed-yes: redeemed-yes, redeemed-no: redeemed-no })
  )
)

(define-public (trade-yes-for-no (market-id uint) (amount-in uint) (min-out uint))
  (let
    (
      (market (unwrap! (get-market market-id) err-market-not-found))
      (reserve-yes (get reserve-yes market))
      (reserve-no (get reserve-no market))
      (amount-out (unwrap! (calculate-trade-output amount-in reserve-yes reserve-no) err-invalid-value))
    )
    (asserts! (> amount-in u0) err-zero-amount)
    (asserts! (>= amount-out min-out) err-slippage-exceeded)

    ;; Update reserves
    (map-set prediction-markets
      { market-id: market-id }
      (merge market {
        reserve-yes: (+ reserve-yes amount-in),
        reserve-no: (- reserve-no amount-out)
      })
    )

    (ok amount-out)
  )
)

(define-public (trade-no-for-yes (market-id uint) (amount-in uint) (min-out uint))
  (let
    (
      (market (unwrap! (get-market market-id) err-market-not-found))
      (reserve-yes (get reserve-yes market))
      (reserve-no (get reserve-no market))
      (amount-out (unwrap! (calculate-trade-output amount-in reserve-no reserve-yes) err-invalid-value))
    )
    (asserts! (> amount-in u0) err-zero-amount)
    (asserts! (>= amount-out min-out) err-slippage-exceeded)

    ;; Update reserves
    (map-set prediction-markets
      { market-id: market-id }
      (merge market {
        reserve-yes: (- reserve-yes amount-out),
        reserve-no: (+ reserve-no amount-in)
      })
    )

    (ok amount-out)
  )
)