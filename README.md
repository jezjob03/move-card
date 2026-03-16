
## Overview

MoveCard is a smart contract system that enables users to purchase, manage, and use digital mobility cards for city transportation. The system supports multiple card types (single-ride, daily, weekly, monthly), balance management, ride validation, and administrative controls.

## Features

### Core Functionality
- **Card Issuance**: Purchase mobility cards with different validity periods
- **Balance Management**: Add funds to cards and track balances
- **Ride Validation**: Validate and deduct fares for transport rides
- **Card Types**: Single-ride, daily pass, weekly pass, and monthly pass options
- **Trip History**: Track all rides taken with timestamps and fare information
- **Card Lifecycle**: Activate, suspend, and reactivate cards as needed

### Administrative Features
- **Contract Owner Controls**: Manage fare prices and system parameters
- **Card Suspension**: Emergency suspension of cards for security
- **Revenue Tracking**: Monitor total system revenue
- **Statistics**: Track total rides and active cards

## Contract Structure

### Data Structures

**Card Types:**
- `single-ride`: One-time use card
- `daily`: 24-hour unlimited rides
- `weekly`: 7-day unlimited rides
- `monthly`: 30-day unlimited rides

**Card Information:**
- Balance tracking
- Card type and expiry
- Active/suspended status
- Total rides taken
- Issuance timestamp

**Trip Records:**
- User principal
- Route information
- Fare amount
- Timestamp
- Card type used

## Usage

### For Users

1. **Purchase a Card**
   ```clarity
   (purchase-card card-type initial-balance)
   ```

2. **Add Balance**
   ```clarity
   (add-balance amount)
   ```

3. **Validate Ride**
   ```clarity
   (validate-ride route-id)
   ```

4. **Check Balance**
   ```clarity
   (get-card-balance user-principal)
   ```

### For Administrators

1. **Update Fare Price**
   ```clarity
   (update-fare-price new-price)
   ```

2. **Suspend Card**
   ```clarity
   (suspend-card user-principal)
   ```

3. **Reactivate Card**
   ```clarity
   (reactivate-card user-principal)
   ```

## Technical Details

- **Language**: Clarity
- **Blockchain**: Stacks
- **Token Standard**: STX for payments
- **Minimum Balance**: 50 micro-STX (u50)
- **Default Fare**: 100 micro-STX (u100)

## Security Features

- Contract owner validation for administrative functions
- Balance verification before ride validation
- Card status checks (active/suspended)
- Expiry validation for time-based cards
- Non-negative balance enforcement

## Error Codes

- `u100`: Unauthorized access
- `u101`: Card not found
- `u102`: Insufficient balance
- `u103`: Invalid card type
- `u104`: Card suspended
- `u105`: Card expired
- `u106`: Invalid amount
- `u107`: Ride not found

## Development

### Prerequisites
- Clarinet installed
- Node.js for testing

### Setup
```bash
cd move-card
clarinet check
```

### Testing
```bash
clarinet test
```

## License

MIT License

## Contributing

Contributions are welcome! Please ensure all contracts pass `clarinet check` before submitting.
