# Community-based Renewable Energy Projects 🌱⚡

A decentralized platform for funding, managing, and rewarding community-based renewable energy projects on the Stacks blockchain.

## Features 🚀

- **Project Creation** 📝 - Register new renewable energy projects with funding goals
- **Community Funding** 💰 - Crowdfund projects with STX tokens
- **Energy Tracking** 📊 - Monitor real-time energy production data
- **Reward Distribution** 🎁 - Automatic rewards based on contribution and energy production
- **Transparent Management** 🔍 - Full on-chain project lifecycle tracking

## Smart Contract Overview 📋

The contract enables:
- Project registration with funding targets and energy capacity
- Community-based funding mechanism
- Energy production tracking and reporting
- Proportional reward distribution to funders
- Project lifecycle management (funding → funded → active)

## Core Functions 🛠️

### Public Functions

#### `create-project`
Create a new renewable energy project.
```clarity
(create-project name description target-amount energy-capacity location deadline)
```

#### `fund-project` 
Contribute STX to fund a project.
```clarity
(fund-project project-id amount)
```

#### `activate-project`
Activate a fully funded project (creator only).
```clarity
(activate-project project-id)
```

#### `update-energy-production`
Report energy production data (creator only).
```clarity
(update-energy-production project-id energy-produced)
```

#### `claim-rewards`
Claim accumulated rewards from energy production.
```clarity
(claim-rewards project-id)
```

### Read-Only Functions

#### `get-project`
Retrieve project information.
```clarity
(get-project project-id)
```

#### `get-project-participant`
Get participant data for a specific project.
```clarity
(get-project-participant project-id participant)
```

#### `calculate-user-rewards`
Calculate available rewards for a user.
```clarity
(calculate-user-rewards project-id participant)
```

## Usage Examples 💡

### 1. Creating a Solar Farm Project
```clarity
(contract-call? .community-renewable-energy create-project
  "Community Solar Farm"
  "50kW solar installation for local community"
  u50000000 ;; 50 STX target
  u50000    ;; 50kW capacity
  "Springfield"
  u1000     ;; deadline block height
)
```

### 2. Funding a Project
```clarity
(contract-call? .community-renewable-energy fund-project
  u1        ;; project ID
  u1000000  ;; 1 STX contribution
)
```

### 3. Checking Rewards
```clarity
(contract-call? .community-renewable-energy calculate-user-rewards
  u1 ;; project ID
  'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7 ;; user address
)
```

## Project Lifecycle 🔄

1. **Creation** 📝 - Project creator registers with target funding and energy capacity
2. **Funding** 💰 - Community members contribute STX tokens
3. **Funded** ✅ - Target amount reached, ready for activation
4. **Active** ⚡ - Project operational, producing energy and generating rewards
5. **Rewards** 🎁 - Participants claim proportional rewards based on contributions

## Reward Mechanism 🏆

- Rewards are distributed proportionally based on contribution amount
- Energy production generates reward pools for participants
- Participants can claim accumulated rewards at any time
- Reward rate: 1,000,000 micro-STX per unit of energy produced

## Getting Started 🚀

### Prerequisites
- [Clarinet](https://github.com/hirosystems/clarinet) installed
- Node.js and npm

### Installation
```bash
git clone <repository-url>
cd Community-based-Renewable-Energy-Projects
npm install
```

### Development
```bash
npm run dev
```

### Testing
```bash
npm test
```

### Contract Verification
```bash
clarinet check
```

## Deployment 🚀

### Devnet
```bash
npm run deploy:devnet
```

### Testnet
```bash
npm run deploy:testnet
```

### Mainnet
```bash
npm run deploy:mainnet
```

## Error Codes 🚨

| Code | Error | Description |
|------|-------|-------------|
| u100 | err-owner-only | Only contract owner can perform this action |
| u101 | err-not-found | Resource not found |
| u102 | err-already-exists | Resource already exists |
| u103 | err-insufficient-funds | Insufficient funds for operation |
| u104 | err-project-inactive | Project is not in correct state |
| u105 | err-funding-complete | Project funding already complete |
| u106 | err-not-participant | User is not a project participant |
| u107 | err-already-claimed | Rewards already claimed |
| u108 | err-no-rewards | No rewards available |



## Security Considerations 🔒

- All project data is stored on-chain for transparency
- Funding is held in the contract until project activation
- Only project creators can update energy production
- Reward calculations are deterministic and verifiable

## License 📄

This project is licensed under the MIT License.

## Support 💬

For questions, issues, or contributions, please open an issue on GitHub.

---

*Building a sustainable future through community-powered renewable energy! 🌍💚*
