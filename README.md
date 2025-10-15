# Decentralized Music Streaming Royalties

A direct artist-to-fan music platform with transparent royalty distribution, fan funding of albums, and listener rewards for discovering new artists.

## Overview

The music industry currently operates on a model where streaming platforms like Spotify keep 70% of revenue while artists receive only small fractions of streaming income. This decentralized platform aims to revolutionize music distribution by:

- Enabling direct artist-to-fan connections
- Providing transparent royalty distribution
- Facilitating fan funding for new albums
- Rewarding listeners for discovering new artists

## Real-World Context

- Spotify pays artists $5B+ annually but keeps 70% of revenue
- Bandcamp gives artists 85-90% of revenue
- Direct fan funding through Patreon generates $1B+ annually for creators
- Artists need more control over their revenue streams and fan relationships

## System Architecture

### Smart Contracts

#### 1. Streaming Royalty Distributor
- Distributes music streaming royalties directly to artists
- Tracks listening metrics and calculates fair payments
- Manages rights ownership and revenue sharing
- Ensures transparent payment distribution

#### 2. Fan Funding Coordinator
- Coordinates fan funding for new albums and projects
- Manages pre-order campaigns and exclusive content
- Distributes rewards to early supporters
- Handles artist-fan interactions and engagement

## Key Features

### For Artists
- **Direct Revenue**: Receive up to 90% of streaming revenue
- **Fan Funding**: Launch crowdfunding campaigns for new projects
- **Rights Management**: Maintain control over music rights and licensing
- **Analytics**: Access detailed listener data and engagement metrics

### For Fans
- **Discovery Rewards**: Earn tokens for discovering and promoting new artists
- **Exclusive Access**: Get early access to new releases and exclusive content
- **Direct Support**: Fund artists directly and receive special perks
- **Community Engagement**: Participate in artist communities and voting

### For the Ecosystem
- **Transparency**: All transactions and royalty distributions are publicly verifiable
- **Lower Fees**: Reduced platform fees compared to traditional streaming services
- **Decentralized Governance**: Community-driven platform decisions
- **Fair Compensation**: Ensures artists receive fair payment for their work

## Getting Started

### Prerequisites
- Clarinet CLI installed
- Stacks wallet for testing
- Node.js for running tests

### Installation

```bash
# Clone the repository
git clone https://github.com/busayobisi580/decentralized-music-streaming-royalties.git
cd decentralized-music-streaming-royalties

# Install dependencies
npm install

# Run contract checks
clarinet check

# Run tests
npm test
```

## Contract Structure

```
contracts/
├── streaming-royalty-distributor.clar    # Main royalty distribution logic
└── fan-funding-coordinator.clar          # Fan funding and campaign management
```

## Usage Examples

### For Artists
1. Register as an artist on the platform
2. Upload music metadata and content hashes
3. Set royalty distribution preferences
4. Launch fan funding campaigns for new projects

### For Fans
1. Create listener profile
2. Stream music and earn discovery rewards
3. Fund favorite artists' projects
4. Access exclusive content and experiences

## Development

### Running Tests
```bash
clarinet test
```

### Deploying Contracts
```bash
clarinet deploy --testnet
```

## Contributing

We welcome contributions from developers, artists, and music industry professionals. Please see our contributing guidelines for more information.

## License

This project is licensed under the MIT License - see the LICENSE file for details.

## Roadmap

- [ ] Core streaming and royalty contracts
- [ ] Fan funding mechanism implementation
- [ ] Discovery reward system
- [ ] Artist verification system
- [ ] Mobile app integration
- [ ] IPFS integration for decentralized storage
- [ ] Cross-platform streaming protocols

## Support

For support and questions, please open an issue in the GitHub repository or contact our development team.

---

*Building the future of music streaming with blockchain technology and fair artist compensation.*