# Nexus Fund 🎰

A decentralized lottery system built on Stacks blockchain with verifiable randomness and automatic prize distribution.

## Overview

Necxus Fund is a trustless, transparent lottery smart contract that leverages Stacks block height for pseudo-random number generation. The system ensures fair winner selection, automatic prize distribution, and complete transparency of all lottery operations.

## Features

### 🎯 Core Functionality
- **Decentralized lottery rounds** with configurable ticket prices and durations
- **Multiple ticket purchases** (up to 100 tickets per user, 10 per transaction)
- **Automatic winner selection** using deterministic randomness
- **Instant prize distribution** with 98% to winner, 2% platform fee
- **Emergency controls** for admin intervention if needed

### 🔒 Security Features
- Owner-only administrative functions
- Comprehensive input validation
- Protection against reentrancy attacks
- Claimed prize tracking to prevent double-claims
- Emergency stop mechanism
- Maximum duration limits (30 days)

### 📊 Tracking & Statistics
- Per-user statistics (wins, spending, earnings)
- Round information and history
- Participant tracking
- Ticket ownership mapping
- Real-time lottery status

## Contract Functions

### Admin Functions

#### `start-lottery`
```clarity
(start-lottery (price uint) (duration uint))
```
- Starts a new lottery round
- Sets ticket price (minimum 1 STX)
- Sets duration in blocks (max 4320 blocks ≈ 30 days)
- Only callable by contract owner

#### `end-lottery`
```clarity
(end-lottery)
```
- Ends current lottery and selects winner
- Must be called after end-block reached
- Uses block height for random selection
- Only callable by contract owner

#### `emergency-stop`
```clarity
(emergency-stop)
```
- Immediately stops active lottery
- Only callable by contract owner
- For emergency situations

### User Functions

#### `buy-tickets`
```clarity
(buy-tickets (num-tickets uint))
```
- Purchase lottery tickets (1-10 per transaction)
- Maximum 100 tickets per user per round
- Automatically transfers STX to contract
- Returns ticket details

#### `claim-prize`
```clarity
(claim-prize (round uint))
```
- Claim winnings from a specific round
- Only callable by the winner
- Automatically distributes prize and platform fee
- One-time claim per round

### Read-Only Functions

#### `get-current-round`
Returns current lottery round number

#### `get-round-info`
Returns complete information for a specific round

#### `get-user-participation`
Returns user's participation details for a round

#### `get-user-stats`
Returns lifetime statistics for a user

#### `get-lottery-status`
Returns current lottery status and configuration

#### `get-ticket-owner`
Returns owner of a specific ticket

## Installation & Deployment

### Prerequisites
- [Clarinet](https://github.com/hirosystems/clarinet) installed
- Stacks wallet with STX for deployment

### Local Development

1. Clone the repository:
```bash
git clone <your-repo>
cd quantum-lottery
```

2. Test the contract:
```bash
clarinet test
```

3. Check for errors:
```bash
clarinet check
```

4. Console testing:
```bash
clarinet console
```

### Deployment

1. Deploy to testnet:
```bash
clarinet deployments generate --testnet
clarinet deployments apply --testnet
```

2. Deploy to mainnet:
```bash
clarinet deployments generate --mainnet
clarinet deployments apply --mainnet
```

## Usage Example

### For Lottery Admin

```clarity
;; Start a lottery with 5 STX tickets, lasting 144 blocks (~1 day)
(contract-call? .quantum-lottery start-lottery u5000000 u144)

;; After duration expires, end lottery and select winner
(contract-call? .quantum-lottery end-lottery)
```

### For Players

```clarity
;; Buy 3 lottery tickets
(contract-call? .quantum-lottery buy-tickets u3)

;; Check your participation
(contract-call? .quantum-lottery get-user-participation u1 tx-sender)

;; If you won, claim your prize
(contract-call? .quantum-lottery claim-prize u1)

;; Check your lifetime stats
(contract-call? .quantum-lottery get-user-stats tx-sender)
```

## Random Number Generation

The contract uses a pseudo-random number generator based on:
- Stacks block height
- Round number
- Linear congruential generator (LCG) algorithm

While not cryptographically secure, this provides sufficient randomness for a lottery system where the seed values cannot be manipulated by participants.

## Fee Structure

- **Platform Fee**: 2% of total pot
- **Winner Prize**: 98% of total pot
- **Minimum Ticket**: 1 STX
- **Gas Costs**: Paid by users for their transactions

## Security Considerations

1. **Admin Trust**: Contract owner has significant control (start/stop lotteries)
2. **Randomness**: Uses blockchain-based pseudo-randomness, not external oracles
3. **Front-running**: Winner selection happens in admin-controlled transaction
4. **Maximum Limits**: Enforced limits on tickets and duration
5. **Refund Mechanism**: Basic refund function included for failed rounds

## Testing

Run the full test suite:
```bash
clarinet test
```

Key test scenarios:
- Lottery lifecycle (start → buy → end → claim)
- Edge cases (no participants, max tickets)
- Security checks (unauthorized access, double claims)
- Statistics tracking
- Emergency procedures

## Contributing

Contributions are welcome! Please:
1. Fork the repository
2. Create a feature branch
3. Add tests for new functionality
4. Ensure `clarinet check` passes
5. Submit a pull request

## License

MIT License - see LICENSE file for details

## Disclaimer

This smart contract is provided as-is. Users should:
- Audit the code before mainnet deployment
- Understand the risks of blockchain-based lotteries
- Comply with local regulations regarding lotteries/gambling
- Test thoroughly on testnet first

## Support

For issues, questions, or suggestions:
- Open an issue on GitHub
- Contact the development team
- Check documentation for updates

## Roadmap

Future enhancements planned:
- [ ] Multiple simultaneous lotteries
- [ ] Configurable fee percentages
- [ ] Ticket gifting mechanism
- [ ] Historical lottery browser
- [ ] Integration with VRF for true randomness
- [ ] Jackpot accumulation for no-winner rounds
- [ ] Referral system
- [ ] STX staking while in lottery pool

---

**Built with ❤️ on Stacks**
