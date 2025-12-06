# Decentralized Stable Coin (DSC)

## 🎯 Project Overview

**Decentralized Stable Coin** is a blockchain-based stablecoin protocol that enables users to create a cryptocurrency pegged to the US Dollar ($1 USD) by depositing crypto collateral. It's a decentralized, algorithmic approach to stable money without relying on a central bank, company, or intermediary.

### Key Features
- ✅ **Decentralized:** No single entity controls the system—rules are enforced by smart contracts
- ✅ **Stable:** DSC tokens always equal $1 USD, making them reliable for transactions
- ✅ **Transparent:** All collateral is verifiable on-chain; anyone can audit the system
- ✅ **Self-Liquidating:** Automated mechanisms ensure the system stays solvent
- ✅ **Permissionless:** Anyone can deposit collateral and mint DSC tokens

---

## 📚 For Non-Technical Users

### What is Decentralized Stable Coin?

**Simple Analogy: A Digital Piggy Bank System**

Imagine a community lending library where:
1. You bring valuable items (Bitcoin, Ethereum) and lock them up
2. The library gives you "library tokens" worth $1 each
3. You can spend those tokens anywhere in the community
4. Whenever you want your items back, you return the tokens
5. The system automatically checks: "Do we have enough items locked up to back all tokens in use?"

That's exactly how DSC works, except the "library" is smart contract code running on blockchain, and the "items" are cryptocurrencies.

### How Does It Work?

#### **Step 1: Deposit Collateral** 💰
- You lock up cryptocurrency (Bitcoin or Ethereum) into the smart contract
- Example: Deposit $10,000 worth of Bitcoin

#### **Step 2: Mint DSC Tokens** 🪙
- The system creates new DSC tokens for you to use
- You can mint up to 50% of your collateral value
- Example: From $10,000 Bitcoin, you can create $5,000 in DSC

#### **Step 3: Use Your DSC** 🏪
- Spend, trade, or transfer your DSC tokens
- Each token is always worth $1 (no volatility)
- Use it like money for purchases, payments, or transfers

#### **Step 4: Get Your Collateral Back** 🔑
- Return (burn) your DSC tokens to the system
- The system destroys those tokens and releases your collateral
- Example: Burn $5,000 DSC → Receive your $10,000 Bitcoin back

### Benefits for Non-Technical Users

| Benefit | Why It Matters |
|---------|-----------------|
| **Stability** | Unlike Bitcoin (which swings wildly), DSC = $1 always. Perfect for actual money. |
| **No Banks** | You own your money directly. No bank can freeze it or charge fees. |
| **Transparent** | Every transaction is public. You can verify everything yourself. |
| **Your Keys, Your Coins** | Only you control your wallet and assets. No company holds your money. |
| **Earn While Holding** | Borrow DSC against your crypto without selling it. Keep your Bitcoin AND get cash. |

---

## 🛠️ For Technical Users

### Architecture

The project consists of three main smart contracts:

#### **1. DecentralizedStableCoin (DSC Token)**
- ERC20 token pegged to USD
- Implements `mint()` and `burn()` functions
- Owned by DSCEngine (the system controls creation/destruction)
- Located in: `src/DecentralizedStableCoin.sol`

#### **2. DSCEngine (Core Protocol)**
- Manages collateral deposits and DSC minting
- Enforces collateral ratios and health factors
- Handles liquidations when necessary
- Uses Chainlink price oracles for real-time collateral valuation
- Located in: `src/DSCEngine.sol`

#### **3. OracleLib (Price Oracle Library)**
- Validates price feed data from Chainlink
- Detects stale prices and prevents price manipulation
- Provides secure price conversion utilities
- Located in: `src/library/Oracle.sol`

### System Parameters

| Parameter | Value | Purpose |
|-----------|-------|---------|
| **Liquidation Threshold** | 50% | Maximum DSC that can be minted per collateral value |
| **Liquidation Bonus** | 10% | Incentive for liquidators to maintain system health |
| **Minimum Health Factor** | 1.0 | Collateral must be 1.5x the minted DSC value (50% threshold) |
| **Supported Collateral** | WETH, WBTC | Ethereum and Bitcoin wrapped tokens |


### Health Factor Mechanism

The system maintains stability through the **health factor**:

```
Health Factor = (Collateral Value × 50%) / DSC Minted
```

- **Health Factor > 1.0:** Account is healthy ✅
- **Health Factor = 1.0:** Maximum leverage reached (at limit)
- **Health Factor < 1.0:** Account is undercollateralized and can be liquidated ❌

### Liquidation Process

If a user's health factor falls below 1.0:
1. Any participant can call `liquidate()`
2. They pay off a portion of the user's DSC debt
3. They receive the user's collateral at a 10% discount (liquidation bonus)
4. The user's debt is reduced, and their health factor improves

This mechanism ensures the system always has sufficient collateral backing all DSC in circulation.


## 🚀 Getting Started

### Prerequisites
- Foundry (Forge)
- Solc ^0.8.25
- OpenZeppelin Contracts
- Chainlink Contracts

### Installation

```bash
# Clone the repository
git clone <repo-url>
cd DecentralizeStableCoin

# Install dependencies
forge install

# Build the project
forge build
```

### Running Tests

```bash
# Run all tests
forge test

# Run specific test
forge test --mt <test_name>

# Run invariant tests
forge test --mt invariant_protocolShouldHaveMoreValueThanTotalSupply

# Generate coverage report
forge coverage
```

### Key Invariants Tested

The project includes fuzz testing to verify critical invariants:

**Invariant: Protocol Value ≥ Total Supply**
- The system always maintains at least as much collateral value as total DSC in circulation
- This ensures every DSC token is backed by real assets

---

## 📊 Use Cases

### 1. **Stablecoin for Transactions**
- Send/receive DSC as stable money without exchange rate risk
- Perfect for international payments and commerce

### 2. **Collateralized Lending**
- Lock up Bitcoin → Get DSC cash → Keep Bitcoin appreciation
- Example: Hold Bitcoin expecting it to go to $100k, but need cash now? Borrow DSC against it.

### 3. **Yield Farming**
- Provide DSC liquidity on DEXs (Uniswap, Curve)
- Earn trading fees while stablecoin is stable

### 4. **Portfolio Hedging**
- Convert volatile assets to stable DSC temporarily
- Re-enter positions when market conditions are favorable

---

## 🔒 Security Features

- **ReentrancyGuard:** Prevents reentrancy attacks on sensitive functions
- **Price Oracle Validation:** Chainlink price feeds with staleness checks
- **Health Factor Enforcement:** Prevents undercollateralized positions
- **Liquidation Mechanism:** Automatic correction of system imbalances
- **Access Controls:** Only DSCEngine can mint/burn DSC tokens

---

## ⚙️ Configuration

### Supported Networks

Currently configured for:
- **Local (Anvil):** Development and testing
- **Sepolia (Testnet):** Ethereum testnet
- **Mainnet:** Production deployment (with appropriate risk assessments)

See `script/HelperConfig.s.sol` for network-specific configurations.

### Price Feeds

The system uses Chainlink oracles for:
- **ETH/USD:** Real-time Ethereum price
- **BTC/USD:** Real-time Bitcoin price

These feeds are checked for staleness to prevent oracle manipulation.

---

## 📁 Project Structure

```
DecentralizeStableCoin/
├── src/
│   ├── DecentralizedStableCoin.sol    # ERC20 DSC token
│   ├── DSCEngine.sol                  # Core protocol logic
│   └── library/
│       └── Oracle.sol                 # Price feed validation
├── script/
│   ├── DeployDSC.s.sol                # Deployment script
│   └── HelperConfig.s.sol             # Network configuration
├── test/
│   ├── unit/                          # Unit tests
│   ├── fuzz/
│   │   ├── Handler.t.sol              # Fuzz test handler
│   │   └── Invariants.t.sol           # Invariant tests
│   └── mocks/
│       └── MockV3Aggregator.sol       # Price feed mocks
└── README.md
```

---

## 📝 License

This project is licensed under the MIT License. 

---

## 👨‍💻 Author

**APIPAWE KATOTO Daniel**

This project was built as an educational implementation of decentralized stablecoin mechanics in the Foundry framework at cyfrin.

---