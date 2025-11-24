# FreelancePay

An escrow system for freelancer payments built on the Stacks blockchain, linking tokenized fund release to project milestones confirmed by both the service provider and the client.

## Overview

FreelancePay is a Clarity smart contract that provides a trustless escrow mechanism for freelancer-client relationships. Funds are held securely in the contract and released incrementally as project milestones are completed and confirmed by both parties.

## Features

- **Milestone-Based Payments**: Break projects into multiple milestones with individual payment amounts
- **Dual Confirmation**: Both client and freelancer must confirm milestone completion before funds release
- **Escrow Protection**: Funds are locked in the smart contract until conditions are met
- **Dispute Resolution**: Built-in dispute mechanism with contract owner arbitration
- **Project Lifecycle Management**: Support for active, completed, cancelled, and disputed project states
- **Role Tracking**: Automatic tracking of user roles (client/freelancer) across projects
- **Flexible Cancellation**: Clients can cancel projects and receive refunds for unreleased funds

## Technical Specifications

- **Blockchain**: Stacks
- **Language**: Clarity
- **Clarity Version**: 3
- **Contract Version**: 1.0.0

### Project Status Codes

| Status | Code | Description |
|--------|------|-------------|
| Active | u1 | Project is ongoing and accepting milestones |
| Completed | u2 | All funds released and project finished |
| Cancelled | u3 | Project cancelled by client |
| Disputed | u4 | Dispute raised, awaiting resolution |

### Error Codes

| Error | Code | Description |
|-------|------|-------------|
| err-owner-only | u100 | Action restricted to contract owner |
| err-not-found | u101 | Project not found |
| err-unauthorized | u102 | Caller not authorized |
| err-already-exists | u103 | Resource already exists |
| err-invalid-amount | u104 | Invalid payment amount |
| err-insufficient-funds | u105 | Insufficient funds available |
| err-milestone-not-found | u106 | Milestone not found |
| err-already-confirmed | u107 | Already confirmed or released |
| err-not-confirmed | u108 | Required confirmations missing |
| err-project-not-active | u109 | Project is not in active status |
| err-invalid-milestone | u110 | Invalid milestone configuration |

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) - Clarity development environment
- [Stacks CLI](https://docs.stacks.co/build-apps/references/stacks-cli) (for deployment)

### Setup

1. Clone the repository:
```bash
git clone <repository-url>
cd FreelancePay
```

2. Install dependencies and check the contract:
```bash
cd FreelancePay_contract
clarinet check
```

3. Run the test console:
```bash
clarinet console
```

## Usage Examples

### Creating a Project

As a client, create a new project with a freelancer and deposit funds:

```clarity
;; Create a project with freelancer address and total amount (in microSTX)
(contract-call? .FreelancePay create-project 'ST2FREELANCER... u1000000)
;; Returns: (ok u0) - project ID
```

### Adding Milestones

The client defines milestones for the project:

```clarity
;; Add a milestone with amount and description
(contract-call? .FreelancePay add-milestone u0 u500000 "Complete frontend design")
;; Returns: (ok u0) - milestone ID

(contract-call? .FreelancePay add-milestone u0 u500000 "Complete backend integration")
;; Returns: (ok u1) - milestone ID
```

### Confirming Milestone Completion

Both parties must confirm a milestone is complete:

```clarity
;; Freelancer confirms milestone completion
(contract-call? .FreelancePay confirm-milestone u0 u0)
;; Returns: (ok true)

;; Client confirms milestone completion
(contract-call? .FreelancePay confirm-milestone u0 u0)
;; Returns: (ok true)
```

### Releasing Milestone Funds

After both confirmations, anyone can trigger the release:

```clarity
;; Release funds for confirmed milestone
(contract-call? .FreelancePay release-milestone u0 u0)
;; Returns: (ok true) - funds transferred to freelancer
```

### Checking Project Status

```clarity
;; Get project details
(contract-call? .FreelancePay get-project u0)

;; Get milestone details
(contract-call? .FreelancePay get-milestone u0 u0)

;; Check remaining escrow balance
(contract-call? .FreelancePay get-escrow-balance u0)

;; Check if milestone is ready for release
(contract-call? .FreelancePay is-milestone-ready u0 u0)
```

### Handling Disputes

```clarity
;; Either party can raise a dispute
(contract-call? .FreelancePay raise-dispute u0)
;; Returns: (ok true)

;; Contract owner resolves dispute by distributing remaining funds
;; (client-refund + freelancer-payment must equal remaining balance)
(contract-call? .FreelancePay resolve-dispute u0 u200000 u300000)
;; Returns: (ok true)
```

## Contract Functions

### Public Functions

#### create-project
```clarity
(define-public (create-project (freelancer principal) (total-amount uint))
```
Creates a new escrow project. The caller becomes the client and must send STX equal to `total-amount`.

**Parameters:**
- `freelancer`: Principal address of the freelancer
- `total-amount`: Total project value in microSTX

**Returns:** Project ID (uint)

---

#### add-milestone
```clarity
(define-public (add-milestone (project-id uint) (amount uint) (description (string-ascii 256)))
```
Adds a new milestone to an existing project. Only callable by the client.

**Parameters:**
- `project-id`: ID of the project
- `amount`: Payment amount for this milestone in microSTX
- `description`: Description of milestone deliverables (max 256 characters)

**Returns:** Milestone ID (uint)

---

#### confirm-milestone
```clarity
(define-public (confirm-milestone (project-id uint) (milestone-id uint))
```
Confirms milestone completion. Can be called by either client or freelancer.

**Parameters:**
- `project-id`: ID of the project
- `milestone-id`: ID of the milestone

**Returns:** Boolean success

---

#### release-milestone
```clarity
(define-public (release-milestone (project-id uint) (milestone-id uint))
```
Releases milestone funds to the freelancer. Requires both parties to have confirmed.

**Parameters:**
- `project-id`: ID of the project
- `milestone-id`: ID of the milestone

**Returns:** Boolean success

---

#### cancel-project
```clarity
(define-public (cancel-project (project-id uint))
```
Cancels the project and refunds remaining funds to the client. Only callable by client.

**Parameters:**
- `project-id`: ID of the project

**Returns:** Boolean success

---

#### complete-project
```clarity
(define-public (complete-project (project-id uint))
```
Marks project as completed. Requires all funds to be released.

**Parameters:**
- `project-id`: ID of the project

**Returns:** Boolean success

---

#### raise-dispute
```clarity
(define-public (raise-dispute (project-id uint))
```
Raises a dispute on the project. Callable by either client or freelancer.

**Parameters:**
- `project-id`: ID of the project

**Returns:** Boolean success

---

#### resolve-dispute
```clarity
(define-public (resolve-dispute (project-id uint) (client-refund uint) (freelancer-payment uint))
```
Resolves a dispute by distributing remaining funds. Only callable by contract owner.

**Parameters:**
- `project-id`: ID of the project
- `client-refund`: Amount to refund to client
- `freelancer-payment`: Amount to pay freelancer

**Returns:** Boolean success

### Read-Only Functions

#### get-project
```clarity
(define-read-only (get-project (project-id uint))
```
Returns project details including client, freelancer, amounts, status, and milestone count.

---

#### get-milestone
```clarity
(define-read-only (get-milestone (project-id uint) (milestone-id uint))
```
Returns milestone details including amount, description, confirmations, and release status.

---

#### get-project-count
```clarity
(define-read-only (get-project-count))
```
Returns the total number of projects created.

---

#### is-milestone-ready
```clarity
(define-read-only (is-milestone-ready (project-id uint) (milestone-id uint))
```
Checks if a milestone has both confirmations and is ready for release.

---

#### get-escrow-balance
```clarity
(define-read-only (get-escrow-balance (project-id uint))
```
Returns the remaining unreleased funds for a project.

---

#### get-user-role
```clarity
(define-read-only (get-user-role (user principal) (project-id uint))
```
Returns the user's role (client or freelancer) in a specific project.

## Deployment Guide

### Local Testing

1. Start the Clarinet console:
```bash
cd FreelancePay_contract
clarinet console
```

2. Test contract functions interactively

### Testnet Deployment

1. Configure your Stacks wallet and network settings

2. Deploy using Clarinet:
```bash
clarinet deployments generate --testnet
clarinet deployments apply -p deployments/default.testnet-plan.yaml
```

### Mainnet Deployment

1. Ensure thorough testing on testnet

2. Generate mainnet deployment plan:
```bash
clarinet deployments generate --mainnet
```

3. Review and apply:
```bash
clarinet deployments apply -p deployments/default.mainnet-plan.yaml
```

## Security Notes

### Access Control
- Only the **client** can create milestones and cancel projects
- Both **client and freelancer** can confirm milestones and raise disputes
- Only the **contract owner** can resolve disputes
- Either party can complete a project (only when all funds released)

### Fund Safety
- All project funds are held in the contract's escrow
- Funds can only be released through dual confirmation
- Cancelled projects automatically refund unreleased funds to the client
- Dispute resolution ensures no funds are locked permanently

### Best Practices
- Always verify the freelancer's address before creating a project
- Define milestones before starting work to avoid disputes
- Keep milestone descriptions clear and measurable
- Confirm milestones promptly to release funds

### Considerations
- The contract owner has ultimate authority in dispute resolution
- Once funds are released to a freelancer, they cannot be recovered
- Project cancellation only refunds unreleased milestone amounts
- There is no time-lock mechanism; disputes must be manually resolved

### Audit Recommendations
- This contract should undergo professional security audit before mainnet deployment
- Test all edge cases thoroughly on testnet
- Verify all principal addresses before transactions

## Data Structures

### Project
```clarity
{
  client: principal,
  freelancer: principal,
  total-amount: uint,
  released-amount: uint,
  milestone-count: uint,
  status: uint,
  created-at: uint
}
```

### Milestone
```clarity
{
  amount: uint,
  description: (string-ascii 256),
  client-confirmed: bool,
  freelancer-confirmed: bool,
  released: bool
}
```

## License

This project is open source. Please review the license file for specific terms.

## Contributing

Contributions are welcome. Please ensure all changes pass `clarinet check` before submitting.

## Support

For issues and feature requests, please open an issue in the repository.
