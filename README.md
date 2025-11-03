# 🧠 Mental Health Support DAO

A decentralized autonomous organization focused on providing community-driven mental health support through funding mechanisms and peer assistance.

## 🌟 Features

- 🤝 **Community Membership**: Join the DAO and become part of a supportive mental health community
- 💰 **Treasury Management**: Contribute funds to support community initiatives
- 🗳️ **Democratic Governance**: Create and vote on proposals for funding and community decisions
- 🆘 **Support Requests**: Create and fund direct support requests for immediate help
- 📊 **Contribution Tracking**: Earn contribution scores and voting power based on participation
- ⚖️ **Weighted Voting**: Voting power increases with contributions and tenure in the DAO

## 🚀 Getting Started

### Prerequisites

- Clarinet CLI installed
- Stacks wallet with STX tokens

### Installation

```bash
clarinet new mental-health-dao
cd mental-health-dao
```

## 📋 Contract Functions

### 🔐 Public Functions

#### `join-dao()`
Join the DAO as a new member and receive a unique member ID.

#### `contribute-funds(amount)`
Contribute STX tokens to the DAO treasury and increase your contribution score.

#### `create-proposal(title, description, funding-amount, proposal-type)`
Create a new proposal for community voting. Proposals run for 144 blocks (~24 hours).

#### `vote-on-proposal(proposal-id, vote)`
Vote on an active proposal. Your voting power is calculated based on contributions and tenure.

#### `execute-proposal(proposal-id)`
Execute a passed proposal after the voting period ends.

#### `create-support-request(category, description, urgency)`
Create a support request for immediate community assistance.

#### `fund-support-request(request-id, amount)`
Directly fund a community member's support request.

#### `close-support-request(request-id)`
Close your own support request when resolved.

### 📖 Read-Only Functions

#### `get-proposal(proposal-id)`
Retrieve proposal details by ID.

#### `get-member-info(address)`
Get member information including contribution score and join date.

#### `get-support-request(request-id)`
Retrieve support request details.

#### `get-treasury-balance()`
Check the current DAO treasury balance.

#### `get-voting-power(address)`
Calculate a member's current voting power.

## 💡 Usage Examples

### Joining the DAO
```clarity
(contract-call? .mental-health-dao join-dao)
```

### Contributing to Treasury
```clarity
(contract-call? .mental-health-dao contribute-funds u1000000)
```

### Creating a Funding Proposal
```clarity
(contract-call? .mental-health-dao create-proposal 
  "Therapy Session Funding" 
  "Funding for community members to access professional therapy sessions"
  u500000
  "funding")
```

### Voting on Proposals
```clarity
(contract-call? .mental-health-dao vote-on-proposal u1 true)
```

### Creating Support Requests
```clarity
(contract-call? .mental-health-dao create-support-request
  "Crisis Support"
  "Need immediate emotional support and guidance"
  u5)
```

## 🏗️ Architecture

The contract implements a comprehensive DAO structure with:

- **Member Management**: Track member contributions and calculate voting power
- **Proposal System**: Democratic decision-making with time-limited voting
- **Treasury Management**: Secure fund handling and distribution
- **Support Network**: Direct peer-to-peer assistance mechanism
- **Incentive System**: Reward active participation with increased influence

## 🔒 Security Features

- Member verification for all actions
- Time-locked proposal execution
- Contribution-based voting power
- Protected treasury functions
- Request ownership validation

## 🤝 Contributing

This is an MVP implementation. Future enhancements could include:

- Multi-signature treasury management
- Professional counselor verification system
- Anonymous support request options
- Integration with mental health resources
- Mobile app interface

## 📄 License

MIT License - Built for the mental health community with ❤️
```

**Git Commit Message:**
```
feat: implement mental health support DAO with governance and funding mechanisms
```

**GitHub Pull Request Title:**
```
🧠 Add Mental Health Support DAO MVP with governance and peer funding
```

**GitHub Pull Request Description:**
```
## 🎯 Overview
This PR introduces a comprehensive Mental Health Support DAO that enables community-driven mental health assistance through decentralized governance and funding mechanisms.

## ✨ Features Added
- **DAO Membership System**: Join and track community members with contribution scoring
- **Democratic Governance**: Proposal creation and weighted voting system based on contributions
- **Treasury Management**: Secure fund collection and distribution for approved proposals  
- **Peer Support Network**: Direct support request creation and community funding
