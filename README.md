# RapidPool

A decentralized liquidity pool smart contract for the Stacks blockchain that dynamically adjusts fee percentages based on pool volatility and trading volume to balance risk and reward.

## Overview

RapidPool is an automated market maker (AMM) that implements a constant product formula (x * y = k) with intelligent fee adjustment mechanisms. The contract monitors trading patterns and market conditions to optimize fees in real-time, providing better protection during volatile periods and competitive rates during stable, high-volume trading.

## Features

### Dynamic Fee Adjustment
- Base fee of 0.30% with automatic adjustments based on market conditions
- Fee range: 0.10% to 1.00% (10-100 basis points)
- Volatility-based fee increases to protect liquidity providers during turbulent markets
- Volume-based fee discounts to reward high-volume trading activity

### Automated Market Making
- Constant product formula (x * y = k) for price discovery
- Slippage protection on all trades and liquidity operations
- Real-time quote calculations without executing trades

### Liquidity Management
- Proportional liquidity provisioning with share-based accounting
- Fair distribution of trading fees to liquidity providers
- Minimum output guarantees to prevent front-running

### Trading Metrics
- 24-hour volume tracking with automatic reset (144 blocks)
- Price change monitoring and volatility calculation
- Trade count accumulation for statistical analysis

## Technical Specifications

### Smart Contract Details
- **Language**: Clarity
- **Blockchain**: Stacks
- **Version**: 1.0.0
- **Clarity Version**: 3

### Fee Structure
| Condition | Fee Adjustment |
|-----------|---------------|
| Base Fee | 0.30% |
| High Volatility (>5%) | +0.20% |
| Medium Volatility (2-5%) | +0.10% |
| High Volume (>10,000 STX/24h) | -0.10% |
| Medium Volume (1,000-10,000 STX/24h) | -0.05% |

### Constants
- **Minimum Fee**: 0.10% (10 basis points)
- **Maximum Fee**: 1.00% (100 basis points)
- **Fee Precision**: 10,000 (for basis point calculations)
- **Volume Reset Period**: 144 blocks (~24 hours)

### Error Codes
- `u100`: Owner-only operation
- `u101`: Insufficient balance
- `u102`: Insufficient liquidity
- `u103`: Invalid amount
- `u104`: Slippage too high
- `u105`: Pool not initialized
- `u106`: Zero amount provided

## Installation

### Prerequisites
- [Clarinet](https://github.com/hirosystems/clarinet) v1.0.0 or higher
- [Node.js](https://nodejs.org/) v16 or higher (for testing)
- Stacks wallet for deployment

### Setup

1. Clone the repository:
```bash
git clone <repository-url>
cd RapidPool
```

2. Navigate to the contract directory:
```bash
cd RapidPool_contract
```

3. Install dependencies:
```bash
npm install
```

4. Run tests:
```bash
clarinet test
```

5. Check contract syntax:
```bash
clarinet check
```

## Usage Examples

### Initializing the Pool

The pool must be initialized by the contract owner before any trading or liquidity operations:

```clarity
;; Initialize with 1,000 token X and 2,000 token Y
(contract-call? .RapidPool initialize-pool u1000000000 u2000000000)
```

### Adding Liquidity

Liquidity providers receive shares proportional to their contribution:

```clarity
;; Add 100 token X and 200 token Y, expecting at least 50 shares
(contract-call? .RapidPool add-liquidity u100000000 u200000000 u50000000)
```

### Removing Liquidity

Burn shares to withdraw proportional amounts of both tokens:

```clarity
;; Burn 50 shares, expecting at least 90 token X and 180 token Y
(contract-call? .RapidPool remove-liquidity u50000000 u90000000 u180000000)
```

### Swapping Tokens

Execute trades with slippage protection:

```clarity
;; Swap 10 token X for token Y, expecting at least 18 token Y
(contract-call? .RapidPool swap-x-for-y u10000000 u18000000)

;; Swap 20 token Y for token X, expecting at least 9 token X
(contract-call? .RapidPool swap-y-for-x u20000000 u9000000)
```

### Querying Pool State

Get real-time information without executing transactions:

```clarity
;; Get current pool reserves and total shares
(contract-call? .RapidPool get-pool-reserves)

;; Get current dynamic fee (in basis points)
(contract-call? .RapidPool get-current-fee)

;; Get pool metrics (volatility, volume, price, etc.)
(contract-call? .RapidPool get-pool-metrics)

;; Get quote for swapping 10 token X
(contract-call? .RapidPool get-swap-x-for-y-quote u10000000)

;; Check liquidity shares for an address
(contract-call? .RapidPool get-liquidity-shares 'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7)
```

## Contract Functions Documentation

### Public Functions

#### `initialize-pool`
Initializes the liquidity pool with initial token reserves.
- **Parameters**:
  - `token-x-amount` (uint): Initial amount of token X
  - `token-y-amount` (uint): Initial amount of token Y
- **Returns**: (ok uint) - Number of initial shares minted
- **Access**: Owner only
- **Requirements**: Pool must not already be initialized, both amounts must be greater than zero

#### `add-liquidity`
Adds liquidity to the pool in exchange for LP shares.
- **Parameters**:
  - `token-x-amount` (uint): Amount of token X to add
  - `token-y-amount` (uint): Amount of token Y to add
  - `min-shares` (uint): Minimum shares to receive (slippage protection)
- **Returns**: (ok uint) - Number of shares minted
- **Requirements**: Pool must be initialized, amounts must be non-zero

#### `remove-liquidity`
Removes liquidity by burning LP shares.
- **Parameters**:
  - `shares-to-burn` (uint): Number of shares to burn
  - `min-token-x` (uint): Minimum token X to receive
  - `min-token-y` (uint): Minimum token Y to receive
- **Returns**: (ok {token-x: uint, token-y: uint})
- **Requirements**: Sufficient shares owned, minimum output requirements met

#### `swap-x-for-y`
Swaps token X for token Y.
- **Parameters**:
  - `token-x-in` (uint): Amount of token X to swap
  - `min-token-y-out` (uint): Minimum token Y to receive
- **Returns**: (ok uint) - Amount of token Y received
- **Side Effects**: Updates volatility metrics, volume, and dynamic fee

#### `swap-y-for-x`
Swaps token Y for token X.
- **Parameters**:
  - `token-y-in` (uint): Amount of token Y to swap
  - `min-token-x-out` (uint): Minimum token X to receive
- **Returns**: (ok uint) - Amount of token X received
- **Side Effects**: Updates volatility metrics, volume, and dynamic fee

### Read-Only Functions

#### `get-pool-reserves`
Returns current pool reserves and total liquidity shares.
- **Returns**: {token-x: uint, token-y: uint, total-shares: uint}

#### `get-current-fee`
Returns the current dynamic fee in basis points.
- **Returns**: uint

#### `get-liquidity-shares`
Returns the number of shares owned by a liquidity provider.
- **Parameters**: `provider` (principal)
- **Returns**: uint

#### `get-user-balances`
Returns token balances available for withdrawal.
- **Parameters**: `user` (principal)
- **Returns**: {token-x: uint, token-y: uint}

#### `get-pool-metrics`
Returns comprehensive pool statistics.
- **Returns**: {volatility: uint, volume-24h: uint, trade-count: uint, current-price: uint, current-fee: uint}

#### `get-swap-x-for-y-quote`
Calculates expected output for a token X to token Y swap without executing.
- **Parameters**: `token-x-in` (uint)
- **Returns**: (ok uint)

#### `get-swap-y-for-x-quote`
Calculates expected output for a token Y to token X swap without executing.
- **Parameters**: `token-y-in` (uint)
- **Returns**: (ok uint)

#### `is-pool-initialized`
Checks if the pool has been initialized.
- **Returns**: bool

## Deployment Guide

### Testnet Deployment

1. Configure your testnet settings in `RapidPool_contract/settings/Testnet.toml`:
```toml
[network]
name = "testnet"
```

2. Deploy using Clarinet:
```bash
cd RapidPool_contract
clarinet deploy --testnet
```

3. Note the deployed contract address for interaction.

### Mainnet Deployment

1. Review and test thoroughly on testnet before mainnet deployment.

2. Configure mainnet settings in `RapidPool_contract/settings/Mainnet.toml`.

3. Ensure you have sufficient STX for deployment fees.

4. Deploy to mainnet:
```bash
clarinet deploy --mainnet
```

5. Verify the contract on a Stacks explorer.

### Post-Deployment Steps

1. Initialize the pool with initial liquidity:
```bash
clarinet console
```
```clarity
(contract-call? .RapidPool initialize-pool <token-x-amount> <token-y-amount>)
```

2. Verify pool initialization:
```clarity
(contract-call? .RapidPool is-pool-initialized)
(contract-call? .RapidPool get-pool-reserves)
```

3. Test a small swap to ensure proper functionality:
```clarity
(contract-call? .RapidPool get-swap-x-for-y-quote u1000000)
```

## Security Notes

### Auditing Recommendations
- This contract has not been professionally audited
- Conduct a thorough security audit before deploying to mainnet
- Test extensively on testnet with various scenarios

### Known Considerations

1. **Price Oracle**: The contract uses internal price tracking based on pool reserves. External price manipulation could affect fee calculations.

2. **Front-Running**: While slippage protection is implemented, users should set appropriate minimum output values to protect against sandwich attacks.

3. **Rounding**: Integer division may cause minor rounding losses in calculations. These are typically negligible but accumulate over many transactions.

4. **Liquidity Withdrawal**: When removing liquidity, tokens are credited to internal balances rather than immediately transferred. Users should implement withdrawal functions or integrate with token contracts.

5. **Volume Reset**: The 24-hour volume tracking resets every 144 blocks. Actual time may vary based on block production rates.

6. **Fee Calculation**: The fee adjustment algorithm uses simple thresholds. More sophisticated models could provide better risk-adjusted pricing.

7. **Owner Privileges**: The contract owner can initialize the pool. After initialization, consider implementing additional governance mechanisms.

### Best Practices for Users

- Always set reasonable slippage tolerances based on pool size and market conditions
- Check current fees before executing large trades using `get-current-fee`
- Use quote functions to preview swap outputs before executing
- Monitor pool metrics regularly if you are a liquidity provider
- Consider the impact of volatility on your liquidity position

### Best Practices for Developers

- Integrate proper token transfer mechanisms (SIP-010 tokens)
- Implement emergency pause functionality for production deployments
- Add access control for administrative functions
- Consider implementing a timelock for sensitive operations
- Monitor contract events and metrics regularly
- Set up alerting for unusual activity (extreme volatility, large trades)

## Contributing

Contributions are welcome! Please follow these guidelines:

1. Fork the repository
2. Create a feature branch
3. Write tests for new functionality
4. Ensure all tests pass with `clarinet test`
5. Submit a pull request with a clear description

## License

This project is available for use under standard open-source licensing terms. Please ensure compliance with applicable regulations when deploying to mainnet.

## Support and Contact

For questions, issues, or feature requests:
- Open an issue on the project repository
- Review the Clarity documentation: https://docs.stacks.co/clarity
- Join the Stacks community: https://stacks.org/community

## Acknowledgments

Built on the Stacks blockchain using Clarity smart contract language. Inspired by automated market maker designs from Uniswap and other decentralized exchange protocols.
