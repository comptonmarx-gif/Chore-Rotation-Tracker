# Chore Rotation Tracker

A comprehensive family chore assignment and completion tracking system built on the Stacks blockchain using Clarity smart contracts.

## Overview

The Chore Rotation Tracker is designed to help families manage household tasks fairly and efficiently. The system automatically rotates chores among family members, tracks completion, and maintains a transparent record of contributions.

## System Architecture

The system consists of two main smart contracts:

### 1. Task Assigner Contract
- **Purpose**: Rotate household tasks among family members fairly
- **Features**:
  - Add and manage family members
  - Create and configure household tasks
  - Automatic fair rotation algorithm
  - Task assignment scheduling
  - Member availability tracking

### 2. Completion Monitor Contract
- **Purpose**: Mark tasks complete and track family member contributions
- **Features**:
  - Task completion verification
  - Contribution scoring system
  - Performance analytics
  - Reward mechanism
  - Completion history tracking

## Core Features

### Family Member Management
- Register family members with unique identifiers
- Track member preferences and availability
- Manage member status (active/inactive)
- Fair rotation ensuring equal distribution

### Task Management
- Create custom household tasks
- Set task difficulty levels and time requirements
- Configure recurring schedules
- Assign priority levels

### Completion Tracking
- Real-time completion status updates
- Photo verification support (hash storage)
- Quality ratings and feedback
- Streak tracking and achievements

### Analytics & Reporting
- Individual contribution statistics
- Family performance metrics
- Task completion rates
- Fairness distribution analysis

## Smart Contract Functions

### Task Assigner Contract
- `add-family-member`: Register a new family member
- `create-task`: Add a new household task
- `assign-next-task`: Get the next assigned task for rotation
- `update-member-availability`: Set member availability status
- `get-member-stats`: Retrieve member participation statistics

### Completion Monitor Contract
- `mark-task-complete`: Complete an assigned task
- `verify-completion`: Verify task completion with optional rating
- `get-completion-history`: Retrieve completion history for analysis
- `calculate-contributions`: Get contribution scores for all members
- `award-achievement`: Grant achievements for milestones

## Installation & Setup

1. Clone the repository
2. Install Clarinet: `npm install -g @hirosystems/clarinet-cli`
3. Navigate to the project directory
4. Run `clarinet check` to validate contracts
5. Deploy to testnet using `clarinet deploy`

## Usage Examples

### Adding Family Members
```clarity
(contract-call? .task-assigner add-family-member u1 "Alice" true)
(contract-call? .task-assigner add-family-member u2 "Bob" true)
```

### Creating Tasks
```clarity
(contract-call? .task-assigner create-task u1 "Kitchen Cleanup" u30 u2)
(contract-call? .task-assigner create-task u2 "Vacuum Living Room" u20 u1)
```

### Completing Tasks
```clarity
(contract-call? .completion-monitor mark-task-complete u1 u1 "task-hash" u5)
```

## Data Structures

### Family Member
- ID: Unique identifier
- Name: Display name
- Active: Participation status
- Tasks Completed: Running total
- Current Streak: Consecutive completions

### Task
- ID: Unique identifier
- Name: Task description
- Duration: Estimated time in minutes
- Difficulty: Complexity level (1-5)
- Frequency: How often it occurs

### Completion Record
- Task ID: Reference to completed task
- Member ID: Who completed it
- Timestamp: When it was completed
- Quality Rating: Performance score (1-5)
- Verification Hash: Optional proof of completion

## Benefits

1. **Fairness**: Automated rotation ensures equal distribution of tasks
2. **Transparency**: All assignments and completions are recorded on-chain
3. **Motivation**: Achievement system encourages participation
4. **Accountability**: Clear tracking of who does what and when
5. **Analytics**: Data-driven insights into family chore patterns

## Technical Details

- **Blockchain**: Stacks
- **Language**: Clarity
- **Testing**: Clarinet framework
- **Storage**: On-chain data maps for persistence
- **Security**: Built-in Clarity safety features

## Contributing

1. Fork the repository
2. Create a feature branch
3. Make your changes
4. Add tests for new functionality
5. Submit a pull request

## License

This project is open source and available under the MIT License.

## Support

For questions, issues, or feature requests, please open an issue on GitHub or contact the development team.

---

*Built with ❤️ for families who want to share household responsibilities fairly and transparently.*