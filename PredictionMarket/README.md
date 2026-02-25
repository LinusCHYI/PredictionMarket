# PredictionMarket

A decentralized prediction market platform on Stacks blockchain using constant-product AMM for binary event betting.

## Overview

Trade YES/NO outcome tokens for future events. Prices reflect market probabilities through the x * y = k formula.

## Key Features

- **Binary Markets**: Trade YES/NO outcome tokens
- **Constant-Product AMM**: Automated pricing via reserve_yes * reserve_no = k
- **Liquidity Rewards**: Earn 0.3% fees from all trades
- **Dynamic Pricing**: Market-driven probability assessment
- **Slippage Protection**: Guaranteed minimum outputs

## Quick Start

### Create a Market

```clarity
(contract-call? .prediction-market create-market
  'SP1ABC.yes-token
  'SP2DEF.no-token
  u1000000   ;; initial YES tokens
  u1000000   ;; initial NO tokens
)
```

### Trade Outcomes

```clarity
;; Buy NO tokens (bet against event)
(contract-call? .prediction-market trade-yes-for-no
  u0       ;; market-id
  u10000   ;; YES tokens to sell
  u9500    ;; min NO tokens to receive
)
```

### Provide Liquidity

```clarity
(contract-call? .prediction-market provide-liquidity
  u0         ;; market-id
  u100000    ;; YES tokens
  u100000    ;; NO tokens
  u95000     ;; min liquidity tokens
)
```

## How Pricing Works

Token prices = market-implied probabilities:
```
P(YES) = reserve_no / (reserve_yes + reserve_no)
P(NO) = reserve_yes / (reserve_yes + reserve_no)
```

**Example**: 
- Reserves: 400k YES / 600k NO
- YES price: 60% → 60% probability
- NO price: 40% → 40% probability

## Market Examples

- **Elections**: "Will Candidate A win?" → YES/NO tokens
- **Sports**: "Will Team X win championship?" → YES/NO tokens  
- **Crypto**: "Will BTC hit $100k by Dec 31?" → YES/NO tokens

## Fee Structure

- **Trading Fee**: 0.3% per trade
- **Distribution**: 100% to liquidity providers
- **No Creation Fee**: Free market creation

## Read-Only Functions

- `get-market`: View market reserves and liquidity
- `get-liquidity-stake`: Check your liquidity position
- `lookup-market`: Find market by outcome tokens
- `estimate-trade`: Preview trade output
- `calculate-trade-output`: Calculate swap amounts

## Error Codes

- `u300`: Unauthorized
- `u301`: Market paused
- `u302`: Insufficient liquidity
- `u303`: Invalid value
- `u304`: Slippage exceeded
- `u305`: Zero amount
- `u306`: Market exists
- `u307`: Market not found
- `u308`: Insufficient balance

## Mathematical Formulas

**Constant Product**: `reserve_yes * reserve_no = k`

**Trade Output**: `amount_out = (amount_in * 997 * reserve_out) / (reserve_in * 1000 + amount_in * 997)`

**Liquidity Tokens**: `tokens = min((amount_yes * liquidity) / reserve_yes, (amount_no * liquidity) / reserve_no)`

## Use Cases

- Political forecasting (elections, policies)
- Sports betting (games, championships)
- Financial predictions (prices, indices)
- Technology events (launches, upgrades)
- Entertainment (awards, shows)

## Security

- Immutable core logic
- No admin withdrawals
- Slippage protection required
- Balance validation
- Overflow protection

## Integration Example

```javascript
// Get market odds
const market = await readContract('get-market', [marketId]);
const yesPrice = market.reserve_no / (market.reserve_yes + market.reserve_no);
console.log(`YES: ${(yesPrice * 100).toFixed(1)}%`);

// Execute trade
const estimate = await readContract('estimate-trade', [marketId, yesToken, amount]);
const minOut = Math.floor(estimate * 0.99);
await writeContract('trade-yes-for-no', [marketId, amount, minOut]);
```

## Roadmap

- [ ] Oracle integration for settlement
- [ ] Multi-outcome markets
- [ ] Time-weighted probabilities
- [ ] Liquidity mining rewards
- [ ] Analytics dashboard
