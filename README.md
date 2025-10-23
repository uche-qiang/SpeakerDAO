# SpeakerDAO

A decentralized autonomous organization (DAO) for managing conference talks, speaker proposals, and audience participation on the Stacks blockchain.

## Overview

SpeakerDAO is a conference programming protocol that enables democratic, community-driven conference organization. Speakers can submit talk proposals, the community votes on which talks should be accepted, and attendees can provide feedback to build speaker reputation over time.

## Features

- **Speaker Registration**: Anyone can register as a speaker and build their reputation
- **Talk Proposals**: Speakers submit talk proposals with title, description, and duration
- **Community Voting**: Community members vote on talk proposals during a configurable voting period
- **Reputation System**: Speakers earn reputation points based on approved talks and audience feedback
- **Attendance Tracking**: Track which community members attended specific talks
- **Feedback System**: Attendees can rate talks (1-5 scale) and provide written feedback
- **Proposal Lifecycle Management**: Proposals move through states: proposed, active, approved/rejected, completed
- **Minimum Reputation Requirements**: Established speakers need minimum reputation to propose (new speakers exempted)

## Technical Specifications

- **Blockchain**: Stacks
- **Smart Contract Language**: Clarity
- **Clarity Version**: 3
- **Contract Name**: SpeakerDAO
- **Version**: 1.0.0

### Key Parameters

- **Voting Period**: 1440 blocks (approximately 10 days)
- **Minimum Reputation to Propose**: 10 points (waived for first-time speakers)
- **Rating Scale**: 1-5 stars
- **Reputation Awards**:
  - Approved proposal: +5 points
  - Feedback rating: +1 to +5 points per rating

### Proposal Status States

| Status | Value | Description |
|--------|-------|-------------|
| Proposed | 1 | Initial state (unused in current implementation) |
| Active | 2 | Proposal is open for voting |
| Approved | 3 | Proposal passed community vote |
| Rejected | 4 | Proposal failed community vote |
| Completed | 5 | Talk has been delivered |

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) - Clarity smart contract development tool
- Node.js (v16 or higher)
- A Stacks wallet for deployment

### Setup

1. Clone the repository:
```bash
git clone <repository-url>
cd SpeakerDAO
```

2. Navigate to the contract directory:
```bash
cd SpeakerDAO_contract
```

3. Install dependencies:
```bash
npm install
```

4. Verify the contract compiles:
```bash
clarinet check
```

5. Run tests (if available):
```bash
clarinet test
```

## Usage Examples

### Register as a Speaker

```clarity
(contract-call? .SpeakerDAO register-speaker)
```

Returns: `(ok true)` on success, or `(err u102)` if already registered

### Submit a Talk Proposal

```clarity
(contract-call? .SpeakerDAO propose-talk
  "Introduction to Clarity Smart Contracts"
  u"A comprehensive guide to building secure smart contracts on Stacks using Clarity. We'll cover syntax, best practices, and common patterns."
  u45)
```

Parameters:
- `title`: ASCII string, max 100 characters
- `description`: UTF-8 string, max 500 characters
- `duration`: Talk duration in minutes

Returns: `(ok proposal-id)` on success

### Vote on a Proposal

```clarity
(contract-call? .SpeakerDAO vote-on-proposal u1 true)
```

Parameters:
- `proposal-id`: The ID of the proposal to vote on
- `vote-for`: `true` to vote in favor, `false` to vote against

Returns: `(ok true)` on success

### Finalize a Proposal

After the voting period ends, anyone can finalize the proposal:

```clarity
(contract-call? .SpeakerDAO finalize-proposal u1)
```

Returns: `(ok {approved: bool, votes-for: uint, votes-against: uint})`

### Mark Attendance

Attendees mark their attendance at approved talks:

```clarity
(contract-call? .SpeakerDAO mark-attendance u1)
```

### Submit Feedback

Attendees who marked attendance can submit feedback:

```clarity
(contract-call? .SpeakerDAO submit-feedback
  u1
  u5
  u"Excellent talk! Clear explanations and great examples.")
```

Parameters:
- `proposal-id`: The ID of the talk
- `rating`: Integer from 1-5
- `feedback`: UTF-8 string, max 200 characters

### Complete a Talk

The speaker or contract owner marks a talk as completed:

```clarity
(contract-call? .SpeakerDAO complete-talk u1)
```

## Contract Functions Documentation

### Public Functions

#### `register-speaker`
Registers the caller as a speaker in the DAO.

**Parameters**: None

**Returns**: `(response bool uint)`

**Errors**:
- `u102`: Speaker already exists

---

#### `propose-talk`
Submits a new talk proposal.

**Parameters**:
- `title` (string-ascii 100): Talk title
- `description` (string-utf8 500): Talk description
- `duration` (uint): Duration in minutes

**Returns**: `(response uint uint)` - proposal ID on success

**Errors**:
- `u103`: Caller is not a registered speaker
- `u107`: Insufficient reputation (< 10 points)

---

#### `vote-on-proposal`
Casts a vote on an active proposal.

**Parameters**:
- `proposal-id` (uint): ID of the proposal
- `vote-for` (bool): true for approval, false for rejection

**Returns**: `(response bool uint)`

**Errors**:
- `u101`: Proposal not found
- `u104`: Proposal is not in active state
- `u105`: Voter has already voted
- `u106`: Voting period has ended

---

#### `finalize-proposal`
Finalizes a proposal after the voting period ends.

**Parameters**:
- `proposal-id` (uint): ID of the proposal to finalize

**Returns**: `(response {approved: bool, votes-for: uint, votes-against: uint} uint)`

**Errors**:
- `u101`: Proposal not found
- `u104`: Proposal is not in active state
- `u106`: Voting period has not ended yet

---

#### `mark-attendance`
Records attendance for an approved talk.

**Parameters**:
- `proposal-id` (uint): ID of the talk

**Returns**: `(response bool uint)`

**Errors**:
- `u101`: Proposal not found
- `u104`: Proposal is not approved

---

#### `submit-feedback`
Submits a rating and feedback for an attended talk.

**Parameters**:
- `proposal-id` (uint): ID of the talk
- `rating` (uint): Rating from 1-5
- `feedback` (string-utf8 200): Written feedback

**Returns**: `(response bool uint)`

**Errors**:
- `u101`: Proposal not found
- `u103`: Caller did not attend the talk
- `u104`: Invalid rating (not between 1-5)

---

#### `complete-talk`
Marks a talk as completed (speaker or owner only).

**Parameters**:
- `proposal-id` (uint): ID of the talk

**Returns**: `(response bool uint)`

**Errors**:
- `u101`: Proposal not found
- `u103`: Caller is not the speaker or contract owner
- `u104`: Proposal is not approved

---

#### `set-voting-period`
Updates the voting period (contract owner only).

**Parameters**:
- `new-period` (uint): New voting period in blocks

**Returns**: `(response bool uint)`

**Errors**:
- `u100`: Caller is not the contract owner

---

### Read-Only Functions

#### `get-speaker`
Retrieves speaker profile information.

**Parameters**:
- `speaker` (principal): Address of the speaker

**Returns**: `(response (optional {reputation: uint, total-talks: uint, joined-at: uint}) uint)`

---

#### `get-proposal`
Retrieves proposal details.

**Parameters**:
- `proposal-id` (uint): ID of the proposal

**Returns**: `(response (optional proposal-data) uint)`

---

#### `get-vote`
Retrieves a specific vote record.

**Parameters**:
- `proposal-id` (uint): ID of the proposal
- `voter` (principal): Address of the voter

**Returns**: `(response (optional {vote: bool, voted-at: uint}) uint)`

---

#### `get-attendance`
Retrieves attendance record.

**Parameters**:
- `proposal-id` (uint): ID of the talk
- `attendee` (principal): Address of the attendee

**Returns**: `(response (optional {attended: bool, rating: (optional uint), feedback: (optional string-utf8)}) uint)`

---

#### `get-proposal-count`
Returns the total number of proposals.

**Returns**: `(response uint uint)`

---

#### `get-voting-period`
Returns the current voting period in blocks.

**Returns**: `(response uint uint)`

---

#### `has-voted`
Checks if an address has voted on a specific proposal.

**Parameters**:
- `proposal-id` (uint): ID of the proposal
- `voter` (principal): Address to check

**Returns**: `(response bool uint)`

## Deployment Guide

### Deploy to Testnet

1. Configure your testnet settings in `SpeakerDAO_contract/settings/Testnet.toml`

2. Deploy using Clarinet:
```bash
clarinet deployments generate --testnet
clarinet deployments apply --testnet
```

### Deploy to Mainnet

1. Review and update `SpeakerDAO_contract/settings/Mainnet.toml`

2. Ensure you have sufficient STX for deployment fees

3. Deploy the contract:
```bash
clarinet deployments generate --mainnet
clarinet deployments apply --mainnet
```

4. Verify the contract deployment on a Stacks explorer

### Post-Deployment Configuration

After deployment, consider:

1. Adjusting the voting period if needed using `set-voting-period`
2. Documenting the contract address for frontend integration
3. Setting up event monitoring for proposal creation and voting
4. Creating initial documentation for your community

## Security Notes

### Access Controls

- **Contract Owner**: Only the contract owner (deployer) can modify the voting period
- **Speaker Authorization**: Only registered speakers can propose talks
- **Voting Restrictions**: Users can only vote once per proposal during the voting period
- **Feedback Authorization**: Only attendees who marked attendance can submit feedback
- **Completion Authorization**: Only the speaker or contract owner can mark talks as completed

### Best Practices

1. **Reputation Gaming**: The current implementation awards reputation based on feedback. Monitor for potential gaming of the system
2. **Voting Period**: The default 1440 blocks (~10 days) should be adjusted based on your community's needs
3. **First-Time Speakers**: New speakers with 0 reputation can propose without meeting the minimum requirement, enabling community growth
4. **Immutable Votes**: Once cast, votes cannot be changed. Users should verify their vote before submitting
5. **No Vote Withdrawal**: Proposals cannot be withdrawn once submitted

### Known Limitations

1. **No Token Weighting**: All votes have equal weight regardless of stake or reputation
2. **Simple Majority**: Proposals pass with simple majority (more yes than no votes)
3. **No Quorum**: No minimum participation threshold for proposal validity
4. **Linear Reputation**: Reputation increases linearly; consider implementing diminishing returns
5. **No Proposal Editing**: Proposals cannot be edited after submission
6. **Storage Considerations**: Large numbers of proposals and votes will increase read costs

### Audit Recommendations

Before production use, consider:

1. Professional smart contract audit
2. Comprehensive test suite covering edge cases
3. Economic modeling of the reputation system
4. Stress testing with high volumes of proposals and votes
5. Community review period for parameter tuning

## Contributing

Contributions are welcome! Please consider:

1. Writing comprehensive tests for new features
2. Following Clarity best practices and style guidelines
3. Documenting new functions thoroughly
4. Considering backwards compatibility
5. Discussing major changes in issues before implementation

## License

Please specify your license here.

## Support

For questions, issues, or feature requests, please open an issue in the repository.

## Acknowledgments

Built on the Stacks blockchain using Clarity smart contracts.
