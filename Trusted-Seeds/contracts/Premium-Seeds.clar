;; Agricultural Seeds Trading Platform Smart Contract
;; A decentralized marketplace connecting farmers with seed suppliers through secure,
;; escrow-protected transactions. Features include quality assurance tracking, vendor
;; reputation management, dispute resolution mechanisms, and transparent peer-to-peer trading.

(define-constant contract-administrator tx-sender)

;; Error codes for operation failures
(define-constant ERR-UNAUTHORIZED-ACCESS (err u100))
(define-constant ERR-RESOURCE-NOT-FOUND (err u101))
(define-constant ERR-INSUFFICIENT-BALANCE (err u102))
(define-constant ERR-PERMISSION-DENIED (err u103))
(define-constant ERR-INVALID-AMOUNT (err u104))
(define-constant ERR-DUPLICATE-ENTRY (err u105))
(define-constant ERR-INVALID-STATE (err u106))
(define-constant ERR-LISTING-EXPIRED (err u107))
(define-constant ERR-INVALID-RATING-VALUE (err u108))
(define-constant ERR-REVIEW-ALREADY-SUBMITTED (err u109))
(define-constant ERR-DISPUTE-ALREADY-FILED (err u110))
(define-constant ERR-INVALID-RESOLUTION (err u111))
(define-constant ERR-VALIDATION-FAILED (err u112))

;; Transaction lifecycle states
(define-constant order-state-pending u0)
(define-constant order-state-confirmed u1)
(define-constant order-state-shipped u2)
(define-constant order-state-delivered u3)
(define-constant order-state-completed u4)
(define-constant order-state-disputed u5)
(define-constant order-state-cancelled u6)

;; Platform operational parameters
(define-data-var listing-id-counter uint u1)
(define-data-var order-id-counter uint u1)
(define-data-var dispute-id-counter uint u1)
(define-data-var transaction-fee-basis-points uint u250)
(define-data-var required-vendor-collateral uint u1000000)

;; Seed product listing repository
(define-map product-listings
    { listing-identifier: uint }
    {
        seller-address: principal,
        crop-category: (string-ascii 50),
        seed-variety: (string-ascii 50),
        product-description: (string-ascii 500),
        unit-price: uint,
        stock-quantity: uint,
        germination-percentage: uint,
        days-to-maturity: uint,
        organic-certified: bool,
        publication-block: uint,
        expiration-block: uint,
        current-status: uint
    }
)

;; Customer order tracking system
(define-map customer-orders
    { order-identifier: uint }
    {
        product-listing-id: uint,
        purchaser-address: principal,
        seller-address: principal,
        ordered-quantity: uint,
        payment-amount: uint,
        delivery-address: (string-ascii 200),
        order-creation-block: uint,
        shipment-block: (optional uint),
        delivery-confirmation-block: (optional uint),
        current-order-state: uint
    }
)

;; Seller reputation and performance tracking
(define-map seller-accounts
    { seller-address: principal }
    {
        completed-transactions: uint,
        total-reviews: uint,
        rating-average: uint,
        collateral-amount: uint,
        trust-score: uint,
        registration-block: uint
    }
)

;; Customer feedback collection system
(define-map transaction-feedback
    { order-identifier: uint, reviewer-address: principal }
    {
        star-rating: uint,
        feedback-text: (string-ascii 500),
        review-submission-block: uint
    }
)

;; Conflict resolution tracking
(define-map transaction-disputes
    { dispute-identifier: uint }
    {
        disputed-order-id: uint,
        filing-party: principal,
        opposing-party: principal,
        dispute-reason: (string-ascii 500),
        supporting-evidence: (string-ascii 1000),
        dispute-filing-block: uint,
        resolution-block: (optional uint),
        resolution-outcome: (optional (string-ascii 500)),
        assigned-moderator: (optional principal)
    }
)

;; Payment protection mechanism
(define-map protected-funds
    { order-identifier: uint }
    { held-amount: uint }
)

;; Seller security deposits
(define-map seller-collateral
    { seller-address: principal }
    { deposited-amount: uint }
)

;; Validates non-empty string inputs
(define-private (validate-string-content (input-text (string-ascii 1000)))
    (> (len input-text) u0)
)

;; Confirms value falls within acceptable bounds
(define-private (validate-numeric-range (input-value uint) (lower-bound uint) (upper-bound uint))
    (and (>= input-value lower-bound) (<= input-value upper-bound))
)

;; Verifies listing record existence
(define-private (verify-listing-exists (listing-identifier uint))
    (and 
        (> listing-identifier u0)
        (< listing-identifier (var-get listing-id-counter))
        (is-some (map-get? product-listings { listing-identifier: listing-identifier }))
    )
)

;; Verifies order record existence
(define-private (verify-order-exists (order-identifier uint))
    (and 
        (> order-identifier u0)
        (< order-identifier (var-get order-id-counter))
        (is-some (map-get? customer-orders { order-identifier: order-identifier }))
    )
)

;; Verifies dispute record existence
(define-private (verify-dispute-exists (dispute-identifier uint))
    (and 
        (> dispute-identifier u0)
        (< dispute-identifier (var-get dispute-id-counter))
        (is-some (map-get? transaction-disputes { dispute-identifier: dispute-identifier }))
    )
)

;; Retrieves product listing details
(define-read-only (fetch-listing-details (listing-identifier uint))
    (map-get? product-listings { listing-identifier: listing-identifier })
)

;; Retrieves order information
(define-read-only (fetch-order-details (order-identifier uint))
    (map-get? customer-orders { order-identifier: order-identifier })
)

;; Retrieves seller profile information
(define-read-only (fetch-seller-profile (seller-address principal))
    (map-get? seller-accounts { seller-address: seller-address })
)

;; Retrieves transaction review data
(define-read-only (fetch-order-feedback (order-identifier uint) (reviewer-address principal))
    (map-get? transaction-feedback { order-identifier: order-identifier, reviewer-address: reviewer-address })
)

;; Retrieves dispute case details
(define-read-only (fetch-dispute-details (dispute-identifier uint))
    (map-get? transaction-disputes { dispute-identifier: dispute-identifier })
)

;; Retrieves escrowed payment amount
(define-read-only (fetch-escrow-balance (order-identifier uint))
    (map-get? protected-funds { order-identifier: order-identifier })
)

;; Retrieves seller collateral balance
(define-read-only (fetch-seller-stake (seller-address principal))
    (map-get? seller-collateral { seller-address: seller-address })
)

;; Returns current platform fee percentage
(define-read-only (fetch-platform-fee-rate)
    (var-get transaction-fee-basis-points)
)

;; Returns minimum required seller stake
(define-read-only (fetch-minimum-collateral)
    (var-get required-vendor-collateral)
)

;; Calculates platform commission on transaction
(define-read-only (compute-transaction-fee (payment-amount uint))
    (/ (* payment-amount (var-get transaction-fee-basis-points)) u10000)
)

;; Registers new seller with security deposit
(define-public (enroll-as-seller (collateral-payment uint))
    (let (
        (existing-collateral (default-to u0 (get deposited-amount (map-get? seller-collateral { seller-address: tx-sender }))))
        (current-seller-profile (map-get? seller-accounts { seller-address: tx-sender }))
        (updated-collateral-total (+ existing-collateral collateral-payment))
    )
        (asserts! (validate-numeric-range collateral-payment (var-get required-vendor-collateral) u1000000000000) ERR-VALIDATION-FAILED)
        (asserts! (>= collateral-payment (var-get required-vendor-collateral)) ERR-INVALID-AMOUNT)
        (try! (stx-transfer? collateral-payment tx-sender (as-contract tx-sender)))
        (map-set seller-collateral
            { seller-address: tx-sender }
            { deposited-amount: updated-collateral-total }
        )
        (match current-seller-profile
            existing-profile
                (map-set seller-accounts
                    { seller-address: tx-sender }
                    (merge existing-profile { collateral-amount: updated-collateral-total })
                )
            (map-set seller-accounts
                { seller-address: tx-sender }
                {
                    completed-transactions: u0,
                    total-reviews: u0,
                    rating-average: u0,
                    collateral-amount: updated-collateral-total,
                    trust-score: u0,
                    registration-block: block-height
                }
            )
        )
        (ok true)
    )
)

;; Publishes new seed product listing
(define-public (publish-seed-listing 
    (crop-category (string-ascii 50))
    (seed-variety (string-ascii 50))
    (product-description (string-ascii 500))
    (unit-price uint)
    (stock-quantity uint)
    (germination-percentage uint)
    (days-to-maturity uint)
    (organic-certified bool)
    (listing-duration-blocks uint)
)
    (let (
        (new-listing-id (var-get listing-id-counter))
        (seller-profile (map-get? seller-accounts { seller-address: tx-sender }))
    )
        (asserts! (validate-string-content crop-category) ERR-VALIDATION-FAILED)
        (asserts! (validate-string-content seed-variety) ERR-VALIDATION-FAILED)
        (asserts! (validate-string-content product-description) ERR-VALIDATION-FAILED)
        (asserts! (validate-numeric-range unit-price u1 u1000000000000) ERR-VALIDATION-FAILED)
        (asserts! (validate-numeric-range stock-quantity u1 u1000000000) ERR-VALIDATION-FAILED)
        (asserts! (validate-numeric-range germination-percentage u0 u100) ERR-VALIDATION-FAILED)
        (asserts! (validate-numeric-range days-to-maturity u1 u1000) ERR-VALIDATION-FAILED)
        (asserts! (validate-numeric-range listing-duration-blocks u1 u1000000) ERR-VALIDATION-FAILED)
        (asserts! (is-some seller-profile) ERR-PERMISSION-DENIED)
        (map-set product-listings
            { listing-identifier: new-listing-id }
            {
                seller-address: tx-sender,
                crop-category: crop-category,
                seed-variety: seed-variety,
                product-description: product-description,
                unit-price: unit-price,
                stock-quantity: stock-quantity,
                germination-percentage: germination-percentage,
                days-to-maturity: days-to-maturity,
                organic-certified: organic-certified,
                publication-block: block-height,
                expiration-block: (+ block-height listing-duration-blocks),
                current-status: order-state-pending
            }
        )
        (var-set listing-id-counter (+ new-listing-id u1))
        (ok new-listing-id)
    )
)

;; Removes active product listing
(define-public (remove-listing (listing-identifier uint))
    (let (
        (listing-data (unwrap! (map-get? product-listings { listing-identifier: listing-identifier }) ERR-RESOURCE-NOT-FOUND))
    )
        (asserts! (verify-listing-exists listing-identifier) ERR-VALIDATION-FAILED)
        (asserts! (is-eq tx-sender (get seller-address listing-data)) ERR-PERMISSION-DENIED)
        (asserts! (is-eq (get current-status listing-data) order-state-pending) ERR-INVALID-STATE)
        (map-set product-listings
            { listing-identifier: listing-identifier }
            (merge listing-data { current-status: order-state-cancelled })
        )
        (ok true)
    )
)

;; Processes seed purchase transaction
(define-public (place-seed-order 
    (listing-identifier uint) 
    (purchase-quantity uint)
    (delivery-address (string-ascii 200))
)
    (let (
        (listing-data (unwrap! (map-get? product-listings { listing-identifier: listing-identifier }) ERR-RESOURCE-NOT-FOUND))
        (new-order-id (var-get order-id-counter))
        (transaction-total (* (get unit-price listing-data) purchase-quantity))
        (platform-commission (compute-transaction-fee transaction-total))
    )
        (asserts! (verify-listing-exists listing-identifier) ERR-VALIDATION-FAILED)
        (asserts! (validate-numeric-range purchase-quantity u1 u1000000000) ERR-VALIDATION-FAILED)
        (asserts! (validate-string-content delivery-address) ERR-VALIDATION-FAILED)
        (asserts! (is-eq (get current-status listing-data) order-state-pending) ERR-INVALID-STATE)
        (asserts! (>= (get stock-quantity listing-data) purchase-quantity) ERR-INSUFFICIENT-BALANCE)
        (asserts! (< block-height (get expiration-block listing-data)) ERR-LISTING-EXPIRED)
        (try! (stx-transfer? transaction-total tx-sender (as-contract tx-sender)))
        (map-set protected-funds
            { order-identifier: new-order-id }
            { held-amount: transaction-total }
        )
        (map-set customer-orders
            { order-identifier: new-order-id }
            {
                product-listing-id: listing-identifier,
                purchaser-address: tx-sender,
                seller-address: (get seller-address listing-data),
                ordered-quantity: purchase-quantity,
                payment-amount: transaction-total,
                delivery-address: delivery-address,
                order-creation-block: block-height,
                shipment-block: none,
                delivery-confirmation-block: none,
                current-order-state: order-state-confirmed
            }
        )
        (map-set product-listings
            { listing-identifier: listing-identifier }
            (merge listing-data { 
                stock-quantity: (- (get stock-quantity listing-data) purchase-quantity),
                current-status: (if (is-eq (- (get stock-quantity listing-data) purchase-quantity) u0) order-state-confirmed order-state-pending)
            })
        )
        (var-set order-id-counter (+ new-order-id u1))
        (ok new-order-id)
    )
)

;; Updates order status to shipped
(define-public (update-shipment-status (order-identifier uint))
    (let (
        (order-data (unwrap! (map-get? customer-orders { order-identifier: order-identifier }) ERR-RESOURCE-NOT-FOUND))
    )
        (asserts! (verify-order-exists order-identifier) ERR-VALIDATION-FAILED)
        (asserts! (is-eq tx-sender (get seller-address order-data)) ERR-PERMISSION-DENIED)
        (asserts! (is-eq (get current-order-state order-data) order-state-confirmed) ERR-INVALID-STATE)
        (map-set customer-orders
            { order-identifier: order-identifier }
            (merge order-data {
                current-order-state: order-state-shipped,
                shipment-block: (some block-height)
            })
        )
        (ok true)
    )
)

;; Finalizes order and releases payment
(define-public (acknowledge-delivery (order-identifier uint))
    (let (
        (order-data (unwrap! (map-get? customer-orders { order-identifier: order-identifier }) ERR-RESOURCE-NOT-FOUND))
        (escrow-data (unwrap! (map-get? protected-funds { order-identifier: order-identifier }) ERR-RESOURCE-NOT-FOUND))
        (platform-commission (compute-transaction-fee (get payment-amount order-data)))
        (seller-payment (- (get payment-amount order-data) platform-commission))
    )
        (asserts! (verify-order-exists order-identifier) ERR-VALIDATION-FAILED)
        (asserts! (is-eq tx-sender (get purchaser-address order-data)) ERR-PERMISSION-DENIED)
        (asserts! (is-eq (get current-order-state order-data) order-state-shipped) ERR-INVALID-STATE)
        (try! (as-contract (stx-transfer? seller-payment tx-sender (get seller-address order-data))))
        (try! (as-contract (stx-transfer? platform-commission tx-sender contract-administrator)))
        (map-delete protected-funds { order-identifier: order-identifier })
        (map-set customer-orders
            { order-identifier: order-identifier }
            (merge order-data {
                current-order-state: order-state-delivered,
                delivery-confirmation-block: (some block-height)
            })
        )
        (let (
            (seller-profile (unwrap! (map-get? seller-accounts { seller-address: (get seller-address order-data) }) ERR-RESOURCE-NOT-FOUND))
        )
            (map-set seller-accounts
                { seller-address: (get seller-address order-data) }
                (merge seller-profile {
                    completed-transactions: (+ (get completed-transactions seller-profile) u1)
                })
            )
        )
        (ok true)
    )
)

;; Records customer rating and feedback
(define-public (record-transaction-review 
    (order-identifier uint) 
    (star-rating uint) 
    (feedback-text (string-ascii 500))
)
    (let (
        (order-data (unwrap! (map-get? customer-orders { order-identifier: order-identifier }) ERR-RESOURCE-NOT-FOUND))
        (previous-review (map-get? transaction-feedback { order-identifier: order-identifier, reviewer-address: tx-sender }))
    )
        (asserts! (verify-order-exists order-identifier) ERR-VALIDATION-FAILED)
        (asserts! (validate-numeric-range star-rating u1 u5) ERR-VALIDATION-FAILED)
        (asserts! (validate-string-content feedback-text) ERR-VALIDATION-FAILED)
        (asserts! (is-eq (get current-order-state order-data) order-state-delivered) ERR-INVALID-STATE)
        (asserts! (or (is-eq tx-sender (get purchaser-address order-data)) (is-eq tx-sender (get seller-address order-data))) ERR-PERMISSION-DENIED)
        (asserts! (is-none previous-review) ERR-REVIEW-ALREADY-SUBMITTED)
        (map-set transaction-feedback
            { order-identifier: order-identifier, reviewer-address: tx-sender }
            {
                star-rating: star-rating,
                feedback-text: feedback-text,
                review-submission-block: block-height
            }
        )
        (if (is-eq tx-sender (get purchaser-address order-data))
            (let (
                (seller-profile (unwrap! (map-get? seller-accounts { seller-address: (get seller-address order-data) }) ERR-RESOURCE-NOT-FOUND))
                (review-count (get total-reviews seller-profile))
                (current-rating-average (get rating-average seller-profile))
                (updated-review-count (+ review-count u1))
                (updated-rating-average (/ (+ (* current-rating-average review-count) (* star-rating u100)) updated-review-count))
            )
                (map-set seller-accounts
                    { seller-address: (get seller-address order-data) }
                    (merge seller-profile {
                        total-reviews: updated-review-count,
                        rating-average: updated-rating-average,
                        trust-score: (+ (get trust-score seller-profile) star-rating)
                    })
                )
            )
            true
        )
        (ok true)
    )
)

;; Initiates dispute resolution process
(define-public (initiate-transaction-dispute 
    (order-identifier uint) 
    (dispute-reason (string-ascii 500))
    (supporting-evidence (string-ascii 1000))
)
    (let (
        (order-data (unwrap! (map-get? customer-orders { order-identifier: order-identifier }) ERR-RESOURCE-NOT-FOUND))
        (new-dispute-id (var-get dispute-id-counter))
    )
        (asserts! (verify-order-exists order-identifier) ERR-VALIDATION-FAILED)
        (asserts! (validate-string-content dispute-reason) ERR-VALIDATION-FAILED)
        (asserts! (validate-string-content supporting-evidence) ERR-VALIDATION-FAILED)
        (asserts! (or (is-eq tx-sender (get purchaser-address order-data)) (is-eq tx-sender (get seller-address order-data))) ERR-PERMISSION-DENIED)
        (asserts! (not (is-eq (get current-order-state order-data) order-state-disputed)) ERR-DISPUTE-ALREADY-FILED)
        (map-set transaction-disputes
            { dispute-identifier: new-dispute-id }
            {
                disputed-order-id: order-identifier,
                filing-party: tx-sender,
                opposing-party: (if (is-eq tx-sender (get purchaser-address order-data)) (get seller-address order-data) (get purchaser-address order-data)),
                dispute-reason: dispute-reason,
                supporting-evidence: supporting-evidence,
                dispute-filing-block: block-height,
                resolution-block: none,
                resolution-outcome: none,
                assigned-moderator: none
            }
        )
        (map-set customer-orders
            { order-identifier: order-identifier }
            (merge order-data { current-order-state: order-state-disputed })
        )
        (var-set dispute-id-counter (+ new-dispute-id u1))
        (ok new-dispute-id)
    )
)

;; Settles dispute with moderator decision
(define-public (settle-transaction-dispute 
    (dispute-identifier uint) 
    (resolution-outcome (string-ascii 500))
    (refund-to-buyer bool)
)
    (let (
        (dispute-data (unwrap! (map-get? transaction-disputes { dispute-identifier: dispute-identifier }) ERR-RESOURCE-NOT-FOUND))
        (order-identifier (get disputed-order-id dispute-data))
        (order-data (unwrap! (map-get? customer-orders { order-identifier: order-identifier }) ERR-RESOURCE-NOT-FOUND))
        (escrow-data (unwrap! (map-get? protected-funds { order-identifier: order-identifier }) ERR-RESOURCE-NOT-FOUND))
    )
        (asserts! (verify-dispute-exists dispute-identifier) ERR-VALIDATION-FAILED)
        (asserts! (validate-string-content resolution-outcome) ERR-VALIDATION-FAILED)
        (asserts! (is-eq tx-sender contract-administrator) ERR-UNAUTHORIZED-ACCESS)
        (asserts! (is-none (get resolution-block dispute-data)) ERR-INVALID-RESOLUTION)
        (if refund-to-buyer
            (try! (as-contract (stx-transfer? (get held-amount escrow-data) tx-sender (get purchaser-address order-data))))
            (let (
                (platform-commission (compute-transaction-fee (get held-amount escrow-data)))
                (seller-payment (- (get held-amount escrow-data) platform-commission))
            )
                (try! (as-contract (stx-transfer? seller-payment tx-sender (get seller-address order-data))))
                (try! (as-contract (stx-transfer? platform-commission tx-sender contract-administrator)))
            )
        )
        (map-delete protected-funds { order-identifier: order-identifier })
        (map-set transaction-disputes
            { dispute-identifier: dispute-identifier }
            (merge dispute-data {
                resolution-block: (some block-height),
                resolution-outcome: (some resolution-outcome),
                assigned-moderator: (some tx-sender)
            })
        )
        (map-set customer-orders
            { order-identifier: order-identifier }
            (merge order-data { current-order-state: order-state-completed })
        )
        (ok true)
    )
)

;; Withdraws seller collateral funds
(define-public (withdraw-seller-collateral (withdrawal-amount uint))
    (let (
        (current-collateral (unwrap! (map-get? seller-collateral { seller-address: tx-sender }) ERR-RESOURCE-NOT-FOUND))
        (remaining-collateral (- (get deposited-amount current-collateral) withdrawal-amount))
    )
        (asserts! (validate-numeric-range withdrawal-amount u1 u1000000000000) ERR-VALIDATION-FAILED)
        (asserts! (>= (get deposited-amount current-collateral) withdrawal-amount) ERR-INSUFFICIENT-BALANCE)
        (asserts! (>= remaining-collateral (var-get required-vendor-collateral)) ERR-INVALID-AMOUNT)
        (try! (as-contract (stx-transfer? withdrawal-amount tx-sender tx-sender)))
        (map-set seller-collateral
            { seller-address: tx-sender }
            { deposited-amount: remaining-collateral }
        )
        (let (
            (seller-profile (unwrap! (map-get? seller-accounts { seller-address: tx-sender }) ERR-RESOURCE-NOT-FOUND))
        )
            (map-set seller-accounts
                { seller-address: tx-sender }
                (merge seller-profile { collateral-amount: remaining-collateral })
            )
        )
        (ok true)
    )
)

;; Adjusts platform commission rate
(define-public (modify-platform-fee (updated-fee-rate uint))
    (begin
        (asserts! (validate-numeric-range updated-fee-rate u0 u1000) ERR-VALIDATION-FAILED)
        (asserts! (is-eq tx-sender contract-administrator) ERR-UNAUTHORIZED-ACCESS)
        (var-set transaction-fee-basis-points updated-fee-rate)
        (ok true)
    )
)

;; Updates minimum seller collateral requirement
(define-public (modify-minimum-collateral (updated-collateral-amount uint))
    (begin
        (asserts! (validate-numeric-range updated-collateral-amount u1 u1000000000000) ERR-VALIDATION-FAILED)
        (asserts! (is-eq tx-sender contract-administrator) ERR-UNAUTHORIZED-ACCESS)
        (var-set required-vendor-collateral updated-collateral-amount)
        (ok true)
    )
)