A blockchain-based logistics coordination system designed to streamline truck delivery scheduling and automated driver compensation for rural market operations.

## Overview

This platform provides decentralized management of delivery routes, truck assignments, and payment processing for rural agricultural markets. Farmers and market operators can schedule deliveries, track shipments, and ensure timely payment to drivers through smart contract automation.

## Core Features

### Delivery Management
- Schedule truck deliveries with specific pickup and drop-off locations
- Track delivery status from creation through completion
- Assign drivers to delivery routes
- Set delivery deadlines and priority levels

### Driver Operations
- Register as verified drivers with vehicle details
- Accept assigned deliveries
- Update delivery progress and status
- Receive automatic payment upon completion

### Payment Automation
- Escrow-based payment system
- Automatic release of funds upon delivery confirmation
- Distance-based fare calculation
- Bonus payments for early deliveries

### Route Optimization
- Record common routes between rural markets
- Track delivery statistics and performance
- Calculate optimal pricing based on distance

## Contract Functions

### Admin Operations
- `register-driver`: Add new drivers to the platform
- `create-route`: Define delivery routes between locations
- `update-route-fare`: Adjust pricing for specific routes

### Market Operator Functions
- `schedule-delivery`: Create new delivery request
- `confirm-delivery`: Verify completed delivery and trigger payment
- `cancel-delivery`: Cancel pending delivery requests

### Driver Functions
- `accept-delivery`: Accept an assigned delivery
- `update-delivery-status`: Report progress during delivery
- `complete-delivery`: Mark delivery as finished

### Query Functions
- `get-delivery-info`: Retrieve delivery details
- `get-driver-info`: View driver profile and statistics
- `get-route-fare`: Check pricing for specific routes
- `get-driver-earnings`: View total earnings for a driver

## Technical Details

### Data Structures

**Drivers**: Vehicle information, license verification, completion stats, earnings

**Deliveries**: Pickup/dropoff locations, cargo details, timeline, payment amount, status tracking

**Routes**: Origin/destination pairs, distance, base fare, delivery count

### Payment Flow

1. Market operator schedules delivery with payment amount locked in escrow
2. Driver accepts and completes delivery
3. Operator confirms successful delivery
4. Smart contract automatically releases payment to driver
5. Platform statistics update

## Usage Example

```clarity
;; Register a driver
(contract-call? .rural-logistics-platform register-driver 
  tx-sender 
  "Toyota Hilux" 
  "DL-12345" 
  u5000)

;; Schedule a delivery
(contract-call? .rural-logistics-platform schedule-delivery 
  "Green Valley Farm" 
  "Central Market Hub" 
  "Fresh vegetables - 500kg" 
  u1000 
  u72)

;; Accept delivery
(contract-call? .rural-logistics-platform accept-delivery u1)

;; Confirm completion
(contract-call? .rural-logistics-platform confirm-delivery u1)
```

## Security Features

- Owner-only admin functions
- Status-based delivery state machine
- Authorization checks for all operations
- Escrow protection for payments

## Development

Built with Clarinet for Clarity smart contract development on the Stacks blockchain.

### Commands

```bash
clarinet check          # Validate contract syntax
clarinet test          # Run test suite
clarinet console       # Interactive REPL
```

## Project Structure

```
rural-logistics-platform/
├── contracts/
│   └── rural-logistics-platform.clar
├── tests/
├── settings/
├── docs/
├── Clarinet.toml
├── package.json
└── README.md
```

## License

MIT
