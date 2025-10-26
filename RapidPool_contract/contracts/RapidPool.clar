;; title: RapidPool
;; version: 1.0.0
;; summary: A liquidity pool with dynamic fee adjustments
;; description: A liquidity pool that dynamically adjusts fee percentages based on
;;              pool volatility and trading volume to balance risk and reward.

;; constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-insufficient-balance (err u101))
(define-constant err-insufficient-liquidity (err u102))
(define-constant err-invalid-amount (err u103))
(define-constant err-slippage-too-high (err u104))
(define-constant err-pool-not-initialized (err u105))
(define-constant err-zero-amount (err u106))

;; Fee constants (in basis points, 1 bp = 0.01%)
(define-constant base-fee u30) ;; 0.30%
(define-constant min-fee u10) ;; 0.10%
(define-constant max-fee u100) ;; 1.00%
(define-constant fee-precision u10000) ;; 100.00%

;; Volatility thresholds
(define-constant low-volatility-threshold u200) ;; 2%
(define-constant high-volatility-threshold u500) ;; 5%

;; Volume thresholds (in STX)
(define-constant low-volume-threshold u1000000000) ;; 1,000 STX
(define-constant high-volume-threshold u10000000000) ;; 10,000 STX

;; data vars
(define-data-var pool-token-x-reserve uint u0)
(define-data-var pool-token-y-reserve uint u0)
(define-data-var total-liquidity-shares uint u0)
(define-data-var current-fee uint base-fee)
(define-data-var pool-initialized bool false)

;; Track trading metrics for volatility calculation
(define-data-var last-price uint u0)
(define-data-var price-change-accumulator uint u0)
(define-data-var trade-count uint u0)
(define-data-var volume-24h uint u0)
(define-data-var last-volume-reset-block uint u0)

;; data maps
(define-map liquidity-providers principal uint)
(define-map user-token-x-balance principal uint)
(define-map user-token-y-balance principal uint)

;; private functions

;; Calculate square root (Babylonian method) - iterative approach
(define-private (sqrt (x uint))
  (if (<= x u1)
    x
    (let
      (
        (guess-1 (/ x u2))
        (guess-2 (/ (+ guess-1 (/ x guess-1)) u2))
        (guess-3 (/ (+ guess-2 (/ x guess-2)) u2))
        (guess-4 (/ (+ guess-3 (/ x guess-3)) u2))
        (guess-5 (/ (+ guess-4 (/ x guess-4)) u2))
        (guess-6 (/ (+ guess-5 (/ x guess-5)) u2))
        (guess-7 (/ (+ guess-6 (/ x guess-6)) u2))
        (guess-8 (/ (+ guess-7 (/ x guess-7)) u2))
      )
      guess-8
    )
  )
)

;; Calculate absolute difference
(define-private (abs-diff (a uint) (b uint))
  (if (> a b)
    (- a b)
    (- b a)
  )
)

;; Calculate current price (token-y per token-x)
(define-private (get-current-price)
  (let
    (
      (reserve-x (var-get pool-token-x-reserve))
      (reserve-y (var-get pool-token-y-reserve))
    )
    (if (is-eq reserve-x u0)
      u0
      (/ (* reserve-y fee-precision) reserve-x)
    )
  )
)

;; Update volatility metrics
(define-private (update-volatility-metrics)
  (let
    (
      (current-price (get-current-price))
      (last-recorded-price (var-get last-price))
    )
    (if (> last-recorded-price u0)
      (let
        (
          (price-change (abs-diff current-price last-recorded-price))
          (price-change-pct (/ (* price-change fee-precision) last-recorded-price))
        )
        (begin
          (var-set price-change-accumulator (+ (var-get price-change-accumulator) price-change-pct))
          (var-set trade-count (+ (var-get trade-count) u1))
          (var-set last-price current-price)
          true
        )
      )
      (begin
        (var-set last-price current-price)
        true
      )
    )
  )
)

;; Calculate volatility (average price change percentage)
(define-private (calculate-volatility)
  (let
    (
      (trades (var-get trade-count))
    )
    (if (is-eq trades u0)
      u0
      (/ (var-get price-change-accumulator) trades)
    )
  )
)

;; Reset volume tracking if 144 blocks (~24h) have passed
(define-private (maybe-reset-volume)
  (let
    (
      (current-block stacks-block-height)
      (last-reset (var-get last-volume-reset-block))
    )
    (if (>= (- current-block last-reset) u144)
      (begin
        (var-set volume-24h u0)
        (var-set last-volume-reset-block current-block)
        true
      )
      true
    )
  )
)

;; Update trading volume
(define-private (update-volume (amount uint))
  (begin
    (maybe-reset-volume)
    (var-set volume-24h (+ (var-get volume-24h) amount))
  )
)

;; Adjust fee based on volatility and volume
(define-private (adjust-fee)
  (let
    (
      (volatility (calculate-volatility))
      (volume (var-get volume-24h))
      (base-adjustment u0)
      (volatility-adjustment
        (if (>= volatility high-volatility-threshold)
          u20 ;; +0.20% for high volatility
          (if (>= volatility low-volatility-threshold)
            u10 ;; +0.10% for medium volatility
            u0  ;; no adjustment for low volatility
          )
        )
      )
      (volume-adjustment
        (if (>= volume high-volume-threshold)
          (- u0 u10) ;; -0.10% for high volume (discount)
          (if (>= volume low-volume-threshold)
            (- u0 u5) ;; -0.05% for medium volume
            u0 ;; no adjustment for low volume
          )
        )
      )
      (new-fee (+ base-fee (+ volatility-adjustment volume-adjustment)))
    )
    ;; Clamp fee between min and max
    (var-set current-fee
      (if (< new-fee min-fee)
        min-fee
        (if (> new-fee max-fee)
          max-fee
          new-fee
        )
      )
    )
  )
)

;; public functions

;; Initialize the pool with initial liquidity
(define-public (initialize-pool (token-x-amount uint) (token-y-amount uint))
  (let
    (
      (initial-shares (sqrt (* token-x-amount token-y-amount)))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (not (var-get pool-initialized)) err-pool-not-initialized)
    (asserts! (and (> token-x-amount u0) (> token-y-amount u0)) err-invalid-amount)

    ;; Set pool reserves
    (var-set pool-token-x-reserve token-x-amount)
    (var-set pool-token-y-reserve token-y-amount)
    (var-set total-liquidity-shares initial-shares)
    (var-set pool-initialized true)
    (var-set last-volume-reset-block stacks-block-height)

    ;; Assign initial shares to owner
    (map-set liquidity-providers tx-sender initial-shares)

    ;; Set initial price
    (var-set last-price (get-current-price))

    (ok initial-shares)
  )
)

;; Add liquidity to the pool
(define-public (add-liquidity (token-x-amount uint) (token-y-amount uint) (min-shares uint))
  (let
    (
      (reserve-x (var-get pool-token-x-reserve))
      (reserve-y (var-get pool-token-y-reserve))
      (total-shares (var-get total-liquidity-shares))
      (shares-from-x (/ (* token-x-amount total-shares) reserve-x))
      (shares-from-y (/ (* token-y-amount total-shares) reserve-y))
      (shares-to-mint (if (< shares-from-x shares-from-y) shares-from-x shares-from-y))
      (current-shares (default-to u0 (map-get? liquidity-providers tx-sender)))
    )
    (asserts! (var-get pool-initialized) err-pool-not-initialized)
    (asserts! (and (> token-x-amount u0) (> token-y-amount u0)) err-zero-amount)
    (asserts! (>= shares-to-mint min-shares) err-slippage-too-high)

    ;; Update reserves
    (var-set pool-token-x-reserve (+ reserve-x token-x-amount))
    (var-set pool-token-y-reserve (+ reserve-y token-y-amount))
    (var-set total-liquidity-shares (+ total-shares shares-to-mint))

    ;; Update provider shares
    (map-set liquidity-providers tx-sender (+ current-shares shares-to-mint))

    (ok shares-to-mint)
  )
)

;; Remove liquidity from the pool
(define-public (remove-liquidity (shares-to-burn uint) (min-token-x uint) (min-token-y uint))
  (let
    (
      (reserve-x (var-get pool-token-x-reserve))
      (reserve-y (var-get pool-token-y-reserve))
      (total-shares (var-get total-liquidity-shares))
      (current-shares (default-to u0 (map-get? liquidity-providers tx-sender)))
      (token-x-out (/ (* shares-to-burn reserve-x) total-shares))
      (token-y-out (/ (* shares-to-burn reserve-y) total-shares))
    )
    (asserts! (var-get pool-initialized) err-pool-not-initialized)
    (asserts! (> shares-to-burn u0) err-zero-amount)
    (asserts! (>= current-shares shares-to-burn) err-insufficient-balance)
    (asserts! (and (>= token-x-out min-token-x) (>= token-y-out min-token-y)) err-slippage-too-high)

    ;; Update reserves
    (var-set pool-token-x-reserve (- reserve-x token-x-out))
    (var-set pool-token-y-reserve (- reserve-y token-y-out))
    (var-set total-liquidity-shares (- total-shares shares-to-burn))

    ;; Update provider shares
    (map-set liquidity-providers tx-sender (- current-shares shares-to-burn))

    ;; Update user balances
    (map-set user-token-x-balance tx-sender
      (+ (default-to u0 (map-get? user-token-x-balance tx-sender)) token-x-out))
    (map-set user-token-y-balance tx-sender
      (+ (default-to u0 (map-get? user-token-y-balance tx-sender)) token-y-out))

    (ok {token-x: token-x-out, token-y: token-y-out})
  )
)

;; Swap token X for token Y
(define-public (swap-x-for-y (token-x-in uint) (min-token-y-out uint))
  (let
    (
      (reserve-x (var-get pool-token-x-reserve))
      (reserve-y (var-get pool-token-y-reserve))
      (fee (var-get current-fee))
      (token-x-after-fee (- token-x-in (/ (* token-x-in fee) fee-precision)))
      (new-reserve-x (+ reserve-x token-x-after-fee))
      (new-reserve-y (/ (* reserve-x reserve-y) new-reserve-x))
      (token-y-out (- reserve-y new-reserve-y))
    )
    (asserts! (var-get pool-initialized) err-pool-not-initialized)
    (asserts! (> token-x-in u0) err-zero-amount)
    (asserts! (> reserve-y token-y-out) err-insufficient-liquidity)
    (asserts! (>= token-y-out min-token-y-out) err-slippage-too-high)

    ;; Update reserves
    (var-set pool-token-x-reserve (+ reserve-x token-x-in))
    (var-set pool-token-y-reserve new-reserve-y)

    ;; Update user balance
    (map-set user-token-y-balance tx-sender
      (+ (default-to u0 (map-get? user-token-y-balance tx-sender)) token-y-out))

    ;; Update metrics
    (update-volatility-metrics)
    (update-volume token-x-in)
    (adjust-fee)

    (ok token-y-out)
  )
)

;; Swap token Y for token X
(define-public (swap-y-for-x (token-y-in uint) (min-token-x-out uint))
  (let
    (
      (reserve-x (var-get pool-token-x-reserve))
      (reserve-y (var-get pool-token-y-reserve))
      (fee (var-get current-fee))
      (token-y-after-fee (- token-y-in (/ (* token-y-in fee) fee-precision)))
      (new-reserve-y (+ reserve-y token-y-after-fee))
      (new-reserve-x (/ (* reserve-x reserve-y) new-reserve-y))
      (token-x-out (- reserve-x new-reserve-x))
    )
    (asserts! (var-get pool-initialized) err-pool-not-initialized)
    (asserts! (> token-y-in u0) err-zero-amount)
    (asserts! (> reserve-x token-x-out) err-insufficient-liquidity)
    (asserts! (>= token-x-out min-token-x-out) err-slippage-too-high)

    ;; Update reserves
    (var-set pool-token-x-reserve new-reserve-x)
    (var-set pool-token-y-reserve (+ reserve-y token-y-in))

    ;; Update user balance
    (map-set user-token-x-balance tx-sender
      (+ (default-to u0 (map-get? user-token-x-balance tx-sender)) token-x-out))

    ;; Update metrics
    (update-volatility-metrics)
    (update-volume token-y-in)
    (adjust-fee)

    (ok token-x-out)
  )
)

;; read-only functions

;; Get pool reserves
(define-read-only (get-pool-reserves)
  {
    token-x: (var-get pool-token-x-reserve),
    token-y: (var-get pool-token-y-reserve),
    total-shares: (var-get total-liquidity-shares)
  }
)

;; Get current dynamic fee
(define-read-only (get-current-fee)
  (var-get current-fee)
)

;; Get liquidity provider shares
(define-read-only (get-liquidity-shares (provider principal))
  (default-to u0 (map-get? liquidity-providers provider))
)

;; Get user token balances
(define-read-only (get-user-balances (user principal))
  {
    token-x: (default-to u0 (map-get? user-token-x-balance user)),
    token-y: (default-to u0 (map-get? user-token-y-balance user))
  }
)

;; Get pool metrics
(define-read-only (get-pool-metrics)
  {
    volatility: (calculate-volatility),
    volume-24h: (var-get volume-24h),
    trade-count: (var-get trade-count),
    current-price: (get-current-price),
    current-fee: (var-get current-fee)
  }
)

;; Calculate expected output for swap (without executing)
(define-read-only (get-swap-x-for-y-quote (token-x-in uint))
  (let
    (
      (reserve-x (var-get pool-token-x-reserve))
      (reserve-y (var-get pool-token-y-reserve))
      (fee (var-get current-fee))
      (token-x-after-fee (- token-x-in (/ (* token-x-in fee) fee-precision)))
      (new-reserve-x (+ reserve-x token-x-after-fee))
      (new-reserve-y (/ (* reserve-x reserve-y) new-reserve-x))
      (token-y-out (- reserve-y new-reserve-y))
    )
    (ok token-y-out)
  )
)

;; Calculate expected output for swap (without executing)
(define-read-only (get-swap-y-for-x-quote (token-y-in uint))
  (let
    (
      (reserve-x (var-get pool-token-x-reserve))
      (reserve-y (var-get pool-token-y-reserve))
      (fee (var-get current-fee))
      (token-y-after-fee (- token-y-in (/ (* token-y-in fee) fee-precision)))
      (new-reserve-y (+ reserve-y token-y-after-fee))
      (new-reserve-x (/ (* reserve-x reserve-y) new-reserve-y))
      (token-x-out (- reserve-x new-reserve-x))
    )
    (ok token-x-out)
  )
)

;; Check if pool is initialized
(define-read-only (is-pool-initialized)
  (var-get pool-initialized)
)
