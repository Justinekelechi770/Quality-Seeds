# Agricultural Seeds Trading Platform Smart Contract

## Overview

A decentralized marketplace built on the Stacks blockchain that connects farmers with seed suppliers through secure, escrow-protected transactions. The platform features quality assurance tracking, vendor reputation management, dispute resolution mechanisms, and transparent peer-to-peer trading.

## Features

### Core Functionality

- **Vendor Registration**: Sellers must register with collateral deposits to ensure commitment and quality
- **Product Listings**: Detailed seed listings with quality metrics including germination rates and maturity periods
- **Escrow Protection**: Automatic fund protection until successful delivery confirmation
- **Reputation System**: Track seller performance through ratings, reviews, and trust scores
- **Dispute Resolution**: Built-in arbitration mechanism for transaction conflicts
- **Platform Fees**: Configurable commission structure (default 2.5%)

### Quality Assurance

Each seed listing includes comprehensive quality metrics:
- Germination percentage
- Days to maturity
- Organic certification status
- Crop category and seed variety
- Stock quantity tracking

## Transaction Lifecycle

1. **Pending**: Initial listing state, available for purchase
2. **Confirmed**: Order placed and payment escrowed
3. **Shipped**: Seller marks order as shipped
4. **Delivered**: Buyer confirms receipt
5. **Completed**: Transaction finalized, payment released
6. **Disputed**: Conflict raised, awaiting resolution
7. **Cancelled**: Listing or order cancelled

## Key Functions

### Seller Operations

**enroll-as-seller**
```clarity
(enroll-as-seller (collateral-payment uint))
```
Register as a seller by depositing the required collateral (default: 1,000,000 microSTX).

**publish-seed-listing**
```clarity
(publish-seed-listing 
    (crop-category string-ascii)
    (seed-variety string-ascii)
    (product-description string-ascii)
    (unit-price uint)
    (stock-quantity uint)
    (germination-percentage uint)
    (days-to-maturity uint)
    (organic-certified bool)
    (listing-duration-blocks uint))
```
Create a new seed product listing with detailed specifications.

**remove-listing**
```clarity
(remove-listing (listing-identifier uint))
```
Remove an active listing before any purchases are made.

**update-shipment-status**
```clarity
(update-shipment-status (order-identifier uint))
```
Mark an order as shipped after dispatch.

**withdraw-seller-collateral**
```clarity
(withdraw-seller-collateral (withdrawal-amount uint))
```
Withdraw collateral funds while maintaining minimum required balance.

### Buyer Operations

**place-seed-order**
```clarity
(place-seed-order 
    (listing-identifier uint)
    (purchase-quantity uint)
    (delivery-address string-ascii))
```
Purchase seeds from an active listing. Payment is held in escrow.

**acknowledge-delivery**
```clarity
(acknowledge-delivery (order-identifier uint))
```
Confirm receipt of seeds, releasing payment to seller.

**record-transaction-review**
```clarity
(record-transaction-review 
    (order-identifier uint)
    (star-rating uint)
    (feedback-text string-ascii))
```
Submit a rating (1-5 stars) and written review after delivery.

### Dispute Management

**initiate-transaction-dispute**
```clarity
(initiate-transaction-dispute 
    (order-identifier uint)
    (dispute-reason string-ascii)
    (supporting-evidence string-ascii))
```
File a dispute for problematic transactions. Available to both buyers and sellers.

**settle-transaction-dispute**
```clarity
(settle-transaction-dispute 
    (dispute-identifier uint)
    (resolution-outcome string-ascii)
    (refund-to-buyer bool))
```
Admin-only function to resolve disputes and distribute escrowed funds.

### Read-Only Functions

- `fetch-listing-details`: Get complete listing information
- `fetch-order-details`: Retrieve order status and details
- `fetch-seller-profile`: View seller reputation and statistics
- `fetch-order-feedback`: Read transaction reviews
- `fetch-dispute-details`: View dispute information
- `fetch-escrow-balance`: Check escrowed funds for an order
- `fetch-seller-stake`: View seller collateral balance
- `fetch-platform-fee-rate`: Get current commission rate
- `compute-transaction-fee`: Calculate platform fee for an amount

### Administrative Functions

**modify-platform-fee**
```clarity
(modify-platform-fee (updated-fee-rate uint))
```
Adjust platform commission rate (in basis points, max 10%).

**modify-minimum-collateral**
```clarity
(modify-minimum-collateral (updated-collateral-amount uint))
```
Update minimum required seller collateral.

## Error Codes

- `ERR-UNAUTHORIZED-ACCESS (100)`: Caller lacks administrative privileges
- `ERR-RESOURCE-NOT-FOUND (101)`: Requested record does not exist
- `ERR-INSUFFICIENT-BALANCE (102)`: Inadequate funds for operation
- `ERR-PERMISSION-DENIED (103)`: Caller not authorized for this action
- `ERR-INVALID-AMOUNT (104)`: Amount outside acceptable range
- `ERR-DUPLICATE-ENTRY (105)`: Record already exists
- `ERR-INVALID-STATE (106)`: Operation not allowed in current state
- `ERR-LISTING-EXPIRED (107)`: Listing past expiration block
- `ERR-INVALID-RATING-VALUE (108)`: Rating outside 1-5 range
- `ERR-REVIEW-ALREADY-SUBMITTED (109)`: Review already exists for this order
- `ERR-DISPUTE-ALREADY-FILED (110)`: Dispute already active for order
- `ERR-INVALID-RESOLUTION (111)`: Dispute already resolved
- `ERR-VALIDATION-FAILED (112)`: Input validation failed

## Platform Parameters

### Default Configuration

- **Platform Fee**: 250 basis points (2.5%)
- **Minimum Seller Collateral**: 1,000,000 microSTX
- **Rating Scale**: 1-5 stars
- **Maximum Description Length**: 500 characters
- **Maximum Evidence Length**: 1000 characters

### Validation Ranges

- **Unit Price**: 1 to 1,000,000,000,000 microSTX
- **Stock Quantity**: 1 to 1,000,000,000 units
- **Germination Percentage**: 0-100%
- **Days to Maturity**: 1-1000 days
- **Listing Duration**: 1-1,000,000 blocks

## Security Features

### Escrow Protection
All buyer payments are held in contract escrow until delivery confirmation or dispute resolution, protecting both parties from fraud.

### Collateral Requirements
Sellers must maintain minimum collateral deposits, incentivizing honest behavior and quality service.

### Reputation System
Transparent tracking of completed transactions, average ratings, and trust scores helps buyers make informed decisions.

### Dispute Resolution
Independent administrator arbitration ensures fair outcomes when conflicts arise.

### State Validation
Strict state machine prevents unauthorized state transitions and ensures proper transaction flow.

## Usage Example

### Seller Workflow

1. Register as seller with collateral deposit
2. Create seed listing with quality specifications
3. Wait for buyer to place order
4. Mark order as shipped after dispatch
5. Receive payment after buyer confirms delivery
6. Accumulate positive reviews to build reputation

### Buyer Workflow

1. Browse available seed listings
2. Place order with delivery address
3. Wait for shipment notification
4. Confirm delivery upon receipt
5. Leave rating and review
6. File dispute if issues arise

## Best Practices

### For Sellers

- Maintain accurate product descriptions and quality metrics
- Ship orders promptly and update status
- Respond to buyer inquiries professionally
- Keep collateral above minimum requirements
- Build reputation through consistent quality

### For Buyers

- Verify seller ratings and review history
- Provide accurate delivery information
- Confirm delivery promptly after receipt
- Leave honest reviews to help community
- Document issues thoroughly before filing disputes