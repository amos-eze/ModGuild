# ModGuild

Player-driven mod and event governance with community voting on gameplay parameters and participation mechanics.

ModGuild is a decentralized governance system built on the Stacks blockchain that enables guild members to propose, vote on, and execute changes to gameplay parameters, community events, and mod approvals. All governance actions are recorded on-chain, giving players transparent and verifiable control over the game ecosystem.

---

## Table of Contents

- [Features](#features)
- [Technical Specifications](#technical-specifications)
- [Installation](#installation)
- [Usage Examples](#usage-examples)
- [Contract Functions Documentation](#contract-functions-documentation)
  - [Membership Functions](#membership-functions)
  - [Governance Proposal Functions](#governance-proposal-functions)
  - [Event Functions](#event-functions)
  - [Mod Submission Functions](#mod-submission-functions)
  - [Read-Only Functions](#read-only-functions)
- [Governance Lifecycle](#governance-lifecycle)
- [Reputation System](#reputation-system)
- [Error Codes](#error-codes)
- [Deployment Guide](#deployment-guide)
- [Security Notes](#security-notes)

---

## Features

**Decentralized Membership**
- Any Stacks wallet can join the guild by paying a one-time 1 STX membership fee
- Members accumulate a reputation score through participation in governance, events, and mod reviews
- Membership records track proposals created, votes cast, and events participated in

**Three-Type Governance System**
- Parameter proposals allow the community to change named gameplay parameters on-chain
- Event proposals authorize the creation of new community events through a vote before any event can be instantiated
- Mod proposals provide a formal on-chain approval pathway for community-submitted game modifications

**Structured Voting**
- Every proposal has a fixed voting window of approximately 10 days (1,440 blocks)
- A minimum quorum of 10 votes is required for a result to be valid
- A proposal passes only when at least 60% of votes are in favour
- Each member may vote once per proposal; double voting is prevented at the contract level
- Any address can finalize a proposal after its voting window closes, making the resolution permissionless

**Community Events**
- Events require a passed and executed governance proposal before they can be created
- Events specify start block, duration, participant cap, and an informational reward amount
- Members register for events individually; the event creator marks completions and awards reputation
- Event creators and the contract owner can deactivate events at any time

**Mod Submission and Approval**
- Members submit mods with a title, description, and version string
- An informal community vote on mods provides a signal before a formal governance proposal is raised
- Formal approval is achieved through a TYPE-MOD governance proposal; on execution the mod is marked approved on-chain and the submitter receives a reputation bonus
- Once approved, a mod can no longer receive informal votes

**On-Chain Gameplay Parameters**
- Gameplay parameters are stored as key-value pairs on-chain
- The contract owner can bootstrap initial parameters at deployment via `initialize-parameter`
- Subsequent changes must go through the full governance proposal lifecycle
- Each parameter record stores the block at which it was last updated and the proposal that changed it

**Treasury**
- Membership fees accumulate in the contract's treasury balance
- The current balance is queryable via a read-only function

---

## Technical Specifications

| Property | Value |
|---|---|
| Blockchain | Stacks |
| Language | Clarity |
| Clarity Version | 3 |
| Epoch | Latest |
| Contract Name | ModGuild |
| Contract Version | 1.0.0 |
| Membership Fee | 1,000,000 microSTX (1 STX) |
| Voting Duration | 1,440 blocks (~10 days at 144 blocks/day) |
| Quorum Threshold | 10 votes minimum |
| Pass Threshold | 60% yes votes |
| Initial Reputation on Join | 10 points |

**Proposal Types**

| Constant | Value | Purpose |
|---|---|---|
| PROPOSAL-TYPE-PARAMETER | 1 | Change a named gameplay parameter |
| PROPOSAL-TYPE-EVENT | 2 | Authorise creation of a new community event |
| PROPOSAL-TYPE-MOD | 3 | Formally approve a submitted mod |

**Proposal Statuses**

| Constant | Value | Meaning |
|---|---|---|
| STATUS-ACTIVE | 1 | Voting is open |
| STATUS-PASSED | 2 | Voting closed; quorum and threshold met |
| STATUS-FAILED | 3 | Voting closed; quorum or threshold not met |
| STATUS-EXECUTED | 4 | Effect has been applied on-chain |

**Development Dependencies**

| Package | Version |
|---|---|
| @hirosystems/clarinet-sdk | ^3.6.0 |
| @stacks/transactions | ^7.2.0 |
| vitest | ^3.2.4 |
| vitest-environment-clarinet | ^2.3.0 |
| chokidar-cli | ^3.0.0 |

---

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) installed and available in your PATH
- [Node.js](https://nodejs.org/) v18 or later
- npm or a compatible package manager

### Steps

1. Clone the repository:

```bash
git clone <repository-url>
cd ModGuild
```

2. Navigate to the contract directory:

```bash
cd ModGuild_contract
```

3. Install JavaScript test dependencies:

```bash
npm install
```

4. Verify the Clarinet project is valid:

```bash
clarinet check
```

### Running Tests

Run the full test suite once:

```bash
npm test
```

Run tests with coverage and cost analysis:

```bash
npm run test:report
```

Watch for changes and re-run tests automatically:

```bash
npm run test:watch
```

---

## Usage Examples

The examples below use the Clarinet console. Start it with:

```bash
clarinet console
```

### Joining the Guild

```clarity
(contract-call? .ModGuild join-guild)
```

Returns `(ok true)` on success. Transfers 1 STX from the caller to the contract.

### Creating a Parameter Proposal

```clarity
(contract-call? .ModGuild create-parameter-proposal
  "Increase XP Multiplier"
  u"Proposal to raise the base XP multiplier from 1x to 2x for all players."
  "xp-multiplier"
  u2
)
```

Returns `(ok <proposal-id>)` on success.

### Voting on a Proposal

```clarity
;; Vote yes on proposal ID 1
(contract-call? .ModGuild vote-on-proposal u1 true)

;; Vote no on proposal ID 1
(contract-call? .ModGuild vote-on-proposal u1 false)
```

### Finalizing a Proposal After Voting Closes

```clarity
(contract-call? .ModGuild finalize-proposal u1)
```

This can be called by any address after the voting window ends.

### Executing a Passed Proposal

```clarity
(contract-call? .ModGuild execute-proposal u1)
```

Must be called by a guild member. Applies the on-chain effect of the proposal.

### Creating an Event Proposal

```clarity
(contract-call? .ModGuild create-event-proposal
  "Summer Tournament 2026"
  u"A PvP tournament open to all guild members during the summer season."
)
```

### Instantiating an Event (After Proposal Executed)

```clarity
;; Assumes proposal ID 3 is a TYPE-EVENT proposal with STATUS-EXECUTED
(contract-call? .ModGuild create-event
  "Summer Tournament 2026"
  u"A PvP tournament open to all guild members during the summer season."
  u150000    ;; start-block
  u720       ;; duration-blocks (~5 days)
  u100       ;; max-participants
  u500000    ;; reward-per-participant (informational, in microSTX or game units)
  u3         ;; proposal-id
)
```

### Registering for an Event

```clarity
(contract-call? .ModGuild register-for-event u1)
```

### Submitting a Mod

```clarity
(contract-call? .ModGuild submit-mod
  "Enhanced Inventory UI"
  u"Adds sorting, filtering, and bulk-action support to the player inventory screen."
  "v1.2.0"
)
```

Returns `(ok <mod-id>)` on success.

### Voting on a Mod (Informal Signal)

```clarity
;; Vote yes on mod ID 1
(contract-call? .ModGuild vote-on-mod u1 true)
```

### Checking a Gameplay Parameter

```clarity
(contract-call? .ModGuild get-parameter "xp-multiplier")
```

### Querying Member Information

```clarity
(contract-call? .ModGuild get-member 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)
```

---

## Contract Functions Documentation

### Membership Functions

---

#### `join-guild`

Joins the ModGuild by paying a one-time membership fee.

**Signature:** `(join-guild) -> (response bool uint)`

**Parameters:** None

**Behaviour:**
- Transfers `MEMBERSHIP-FEE` (1,000,000 microSTX) from the caller to the contract
- Creates a member record with an initial reputation of 10
- Increments the global member count and treasury balance

**Errors:**
- `ERR-ALREADY-MEMBER (u101)` - Caller is already a guild member

**Reputation Change:** +10 (initial grant on join)

---

#### `leave-guild`

Voluntarily removes the caller from the guild. The membership fee is non-refundable.

**Signature:** `(leave-guild) -> (response bool uint)`

**Parameters:** None

**Behaviour:**
- Deletes the caller's member record
- Decrements the global member count

**Errors:**
- `ERR-NOT-MEMBER (u102)` - Caller is not a guild member

---

### Governance Proposal Functions

---

#### `create-parameter-proposal`

Creates a governance proposal to update a named gameplay parameter.

**Signature:** `(create-parameter-proposal title description parameter-key parameter-value) -> (response uint uint)`

**Parameters:**

| Name | Type | Description |
|---|---|---|
| title | (string-ascii 64) | Short human-readable title for the proposal |
| description | (string-utf8 256) | Detailed explanation of the proposed change |
| parameter-key | (string-ascii 32) | Identifier for the parameter to change (e.g., "xp-multiplier", "spawn-rate") |
| parameter-value | uint | New value to assign to the parameter |

**Returns:** `(ok proposal-id)` on success

**Errors:**
- `ERR-NOT-MEMBER (u102)` - Caller is not a guild member
- `ERR-INVALID-INPUT (u112)` - Title or parameter-key is empty

**Reputation Change:** +5 to proposer

---

#### `create-event-proposal`

Creates a governance proposal to authorise the creation of a new community event. An event cannot be instantiated until this proposal is executed.

**Signature:** `(create-event-proposal title description) -> (response uint uint)`

**Parameters:**

| Name | Type | Description |
|---|---|---|
| title | (string-ascii 64) | Short human-readable title for the event proposal |
| description | (string-utf8 256) | Description of the intended event |

**Returns:** `(ok proposal-id)` on success

**Errors:**
- `ERR-NOT-MEMBER (u102)` - Caller is not a guild member
- `ERR-INVALID-INPUT (u112)` - Title is empty

**Reputation Change:** +5 to proposer

---

#### `create-mod-proposal`

Creates a governance proposal to formally approve a previously submitted mod.

**Signature:** `(create-mod-proposal title description mod-id) -> (response uint uint)`

**Parameters:**

| Name | Type | Description |
|---|---|---|
| title | (string-ascii 64) | Short human-readable title for the mod approval proposal |
| description | (string-utf8 256) | Justification for approving the mod |
| mod-id | uint | ID of the mod submission to formally approve |

**Returns:** `(ok proposal-id)` on success

**Errors:**
- `ERR-NOT-MEMBER (u102)` - Caller is not a guild member
- `ERR-INVALID-INPUT (u112)` - Title is empty
- `ERR-MOD-NOT-FOUND (u111)` - No mod exists with the given mod-id

**Reputation Change:** +5 to proposer

---

#### `vote-on-proposal`

Casts a yes or no vote on an active proposal.

**Signature:** `(vote-on-proposal proposal-id vote-yes) -> (response bool uint)`

**Parameters:**

| Name | Type | Description |
|---|---|---|
| proposal-id | uint | ID of the proposal to vote on |
| vote-yes | bool | `true` for a yes vote, `false` for a no vote |

**Errors:**
- `ERR-NOT-MEMBER (u102)` - Caller is not a guild member
- `ERR-PROPOSAL-NOT-FOUND (u103)` - No proposal exists with the given ID
- `ERR-VOTING-CLOSED (u105)` - Voting window has ended or proposal is not active
- `ERR-ALREADY-VOTED (u104)` - Caller has already voted on this proposal

**Reputation Change:** +2 to voter

---

#### `finalize-proposal`

Resolves a proposal after its voting window has closed. Sets the status to either PASSED or FAILED based on quorum and threshold checks. This function is permissionless and can be called by any address.

**Signature:** `(finalize-proposal proposal-id) -> (response bool uint)`

**Parameters:**

| Name | Type | Description |
|---|---|---|
| proposal-id | uint | ID of the proposal to finalize |

**Pass conditions (both must be true):**
- Total votes >= `QUORUM-THRESHOLD` (10)
- Yes vote percentage >= `PASS-THRESHOLD` (60%)

**Errors:**
- `ERR-PROPOSAL-NOT-FOUND (u103)` - No proposal exists with the given ID
- `ERR-VOTING-CLOSED (u105)` - Proposal is not in ACTIVE status
- `ERR-VOTING-OPEN (u106)` - Voting window has not yet ended

---

#### `execute-proposal`

Applies the on-chain effect of a proposal that has been finalized with PASSED status. The exact effect depends on the proposal type:

- **PROPOSAL-TYPE-PARAMETER:** Updates or creates the named entry in the `gameplay-parameters` map
- **PROPOSAL-TYPE-MOD:** Marks the referenced mod as approved and records the proposal ID on the mod entry. Awards +20 reputation to the mod submitter
- **PROPOSAL-TYPE-EVENT:** Marks the proposal as EXECUTED so `create-event` can reference it. No other on-chain state change

**Signature:** `(execute-proposal proposal-id) -> (response bool uint)`

**Parameters:**

| Name | Type | Description |
|---|---|---|
| proposal-id | uint | ID of the passed proposal to execute |

**Errors:**
- `ERR-NOT-MEMBER (u102)` - Caller is not a guild member
- `ERR-PROPOSAL-NOT-FOUND (u103)` - No proposal exists with the given ID
- `ERR-PROPOSAL-FAILED (u107)` - Proposal is not in PASSED status
- `ERR-MOD-NOT-FOUND (u111)` - Referenced mod not found (TYPE-MOD proposals only)

**Reputation Change:** +10 to executor; additionally +20 to mod submitter for TYPE-MOD proposals

---

### Event Functions

---

#### `create-event`

Instantiates a new community event. Requires a corresponding TYPE-EVENT proposal that has been finalized and executed.

**Signature:** `(create-event title description start-block duration-blocks max-participants reward-per-participant proposal-id) -> (response uint uint)`

**Parameters:**

| Name | Type | Description |
|---|---|---|
| title | (string-ascii 64) | Event title |
| description | (string-utf8 256) | Event description |
| start-block | uint | Stacks block height at which participation opens |
| duration-blocks | uint | Number of blocks the event runs for |
| max-participants | uint | Hard cap on the number of registrations |
| reward-per-participant | uint | Informational reward amount; fulfilment is handled off-chain |
| proposal-id | uint | ID of the executed TYPE-EVENT proposal authorising this event |

**Returns:** `(ok event-id)` on success

**Errors:**
- `ERR-NOT-MEMBER (u102)` - Caller is not a guild member
- `ERR-PROPOSAL-NOT-FOUND (u103)` - No proposal exists with the given ID
- `ERR-PROPOSAL-FAILED (u107)` - Referenced proposal is not in EXECUTED status
- `ERR-INVALID-PARAMETER (u109)` - Referenced proposal is not of TYPE-EVENT
- `ERR-INVALID-INPUT (u112)` - Title is empty, max-participants is zero, or duration-blocks is zero

**Reputation Change:** +15 to creator

---

#### `register-for-event`

Registers the caller as a participant in an active event.

**Signature:** `(register-for-event event-id) -> (response bool uint)`

**Parameters:**

| Name | Type | Description |
|---|---|---|
| event-id | uint | ID of the event to register for |

**Errors:**
- `ERR-NOT-MEMBER (u102)` - Caller is not a guild member
- `ERR-EVENT-NOT-FOUND (u110)` - No event exists with the given ID
- `ERR-EVENT-NOT-ACTIVE (u113)` - Event is inactive or its end block has passed
- `ERR-INVALID-INPUT (u112)` - Event has reached its participant cap
- `ERR-ALREADY-REGISTERED (u114)` - Caller is already registered for this event

---

#### `complete-event-participation`

Marks a registered participant's attendance as completed. Only the event creator can call this function. Awards reputation to the participant and increments their event participation counter.

**Signature:** `(complete-event-participation event-id participant) -> (response bool uint)`

**Parameters:**

| Name | Type | Description |
|---|---|---|
| event-id | uint | ID of the event |
| participant | principal | Address of the participant to mark as completed |

**Errors:**
- `ERR-EVENT-NOT-FOUND (u110)` - No event exists with the given ID
- `ERR-INVALID-INPUT (u112)` - Participant has no registration record for this event
- `ERR-NOT-AUTHORIZED (u100)` - Caller is not the event creator
- `ERR-ALREADY-COMPLETED (u116)` - Participant's attendance has already been marked complete

**Reputation Change:** +8 to participant

---

#### `deactivate-event`

Sets an event's `is-active` flag to false, preventing further registrations.

**Signature:** `(deactivate-event event-id) -> (response bool uint)`

**Parameters:**

| Name | Type | Description |
|---|---|---|
| event-id | uint | ID of the event to deactivate |

**Errors:**
- `ERR-EVENT-NOT-FOUND (u110)` - No event exists with the given ID
- `ERR-NOT-AUTHORIZED (u100)` - Caller is neither the event creator nor the contract owner

---

### Mod Submission Functions

---

#### `submit-mod`

Submits a new mod for community review. The mod begins with zero votes and an unapproved status. A small reputation bonus is awarded for submitting.

**Signature:** `(submit-mod title description version) -> (response uint uint)`

**Parameters:**

| Name | Type | Description |
|---|---|---|
| title | (string-ascii 64) | Mod title |
| description | (string-utf8 256) | Description of what the mod does |
| version | (string-ascii 16) | Version string (e.g., "v1.0.0") |

**Returns:** `(ok mod-id)` on success

**Errors:**
- `ERR-NOT-MEMBER (u102)` - Caller is not a guild member
- `ERR-INVALID-INPUT (u112)` - Title or version is empty

**Reputation Change:** +3 to submitter

---

#### `vote-on-mod`

Casts an informal community vote on a mod before formal governance approval. This vote is a signal and does not on its own approve or reject the mod. Once a mod is formally approved via `execute-proposal`, voting on it is closed.

**Signature:** `(vote-on-mod mod-id vote-yes) -> (response bool uint)`

**Parameters:**

| Name | Type | Description |
|---|---|---|
| mod-id | uint | ID of the mod to vote on |
| vote-yes | bool | `true` for a yes vote, `false` for a no vote |

**Errors:**
- `ERR-NOT-MEMBER (u102)` - Caller is not a guild member
- `ERR-MOD-NOT-FOUND (u111)` - No mod exists with the given ID
- `ERR-PROPOSAL-ALREADY-EXECUTED (u108)` - Mod has already been formally approved
- `ERR-MOD-ALREADY-VOTED (u115)` - Caller has already voted on this mod

**Reputation Change:** +1 to voter

---

#### `initialize-parameter`

Bootstraps a gameplay parameter directly without a governance proposal. Restricted to the contract owner and intended for initial setup at deployment. All subsequent changes to parameters must go through a PROPOSAL-TYPE-PARAMETER governance vote.

**Signature:** `(initialize-parameter param-key param-value) -> (response bool uint)`

**Parameters:**

| Name | Type | Description |
|---|---|---|
| param-key | (string-ascii 32) | Parameter identifier |
| param-value | uint | Initial value for the parameter |

**Errors:**
- `ERR-NOT-AUTHORIZED (u100)` - Caller is not the contract owner
- `ERR-INVALID-INPUT (u112)` - param-key is empty

---

### Read-Only Functions

These functions do not modify state and can be called at no cost by any address.

---

#### Membership Queries

| Function | Parameters | Returns | Description |
|---|---|---|---|
| `get-member` | `addr: principal` | `(optional member-record)` | Full member record including reputation, proposal and vote counts |
| `get-is-member` | `addr: principal` | `bool` | Whether the address is a current guild member |
| `get-member-count` | none | `uint` | Total number of active guild members |

---

#### Proposal Queries

| Function | Parameters | Returns | Description |
|---|---|---|---|
| `get-proposal` | `proposal-id: uint` | `(optional proposal-record)` | Full proposal record including vote tallies and status |
| `get-proposal-count` | none | `uint` | Total number of proposals ever created |
| `get-proposal-vote` | `proposal-id: uint, voter: principal` | `(optional {voted-yes: bool})` | Whether a specific member voted yes or no on a proposal |
| `get-is-voting-open` | `proposal-id: uint` | `bool` | Whether a proposal is currently accepting votes |
| `get-proposal-pass-percentage` | `proposal-id: uint` | `(optional uint)` | Current yes vote percentage (0-100) for a proposal |

---

#### Parameter Queries

| Function | Parameters | Returns | Description |
|---|---|---|---|
| `get-parameter` | `param-key: (string-ascii 32)` | `(optional parameter-record)` | Current value, last-updated block, and updating proposal ID for a parameter |

---

#### Event Queries

| Function | Parameters | Returns | Description |
|---|---|---|---|
| `get-event` | `event-id: uint` | `(optional event-record)` | Full event record including participant count and active status |
| `get-event-count` | none | `uint` | Total number of events ever created |
| `get-event-registration` | `event-id: uint, participant: principal` | `(optional registration-record)` | Registration status and completion flag for a participant |

---

#### Mod Queries

| Function | Parameters | Returns | Description |
|---|---|---|---|
| `get-mod` | `mod-id: uint` | `(optional mod-record)` | Full mod record including vote tallies and approval status |
| `get-mod-count` | none | `uint` | Total number of mods ever submitted |
| `get-mod-vote` | `mod-id: uint, voter: principal` | `(optional {voted-yes: bool})` | Whether a specific member voted yes or no on a mod |

---

#### Treasury Queries

| Function | Parameters | Returns | Description |
|---|---|---|---|
| `get-treasury-balance` | none | `uint` | Accumulated membership fees held by the contract (in microSTX) |

---

## Governance Lifecycle

The following diagrams outline the standard workflow for each proposal type.

### Parameter Change

```
Member calls create-parameter-proposal
        |
        v
Proposal STATUS-ACTIVE (voting open for ~10 days)
        |
        v
Members call vote-on-proposal
        |
        v
Anyone calls finalize-proposal (after voting ends)
        |
        +-- quorum >= 10 AND yes% >= 60 --> STATUS-PASSED
        +-- otherwise                    --> STATUS-FAILED
        |
        v (if PASSED)
Any member calls execute-proposal
        |
        v
gameplay-parameters map updated on-chain
Proposal STATUS-EXECUTED
```

### Event Creation

```
Member calls create-event-proposal
        |
        v
Proposal voted on and finalized (same as above)
        |
        v (if PASSED)
Any member calls execute-proposal --> STATUS-EXECUTED
        |
        v
Any member calls create-event (referencing proposal-id)
        |
        v
Event is live; members call register-for-event
        |
        v
Event creator calls complete-event-participation for each attendee
```

### Mod Approval

```
Member calls submit-mod
        |
        v
Members call vote-on-mod (informal signal)
        |
        v
Member calls create-mod-proposal (referencing mod-id)
        |
        v
Proposal voted on, finalized, and executed
        |
        v
Mod is-approved = true; submitter receives +20 reputation
```

---

## Reputation System

Reputation is a non-transferable on-chain score reflecting a member's level of participation. It is awarded automatically by contract functions and is visible in member records.

| Action | Reputation Awarded | Recipient |
|---|---|---|
| Join guild | +10 | New member |
| Create any proposal | +5 | Proposer |
| Vote on a proposal | +2 | Voter |
| Execute a proposal | +10 | Executor |
| Create an event | +15 | Event creator |
| Complete event participation | +8 | Participant |
| Submit a mod | +3 | Submitter |
| Vote on a mod (informal) | +1 | Voter |
| Mod formally approved | +20 | Mod submitter |

Reputation has no direct on-chain enforcement mechanism in the current version; it serves as a transparent, tamper-proof track record for off-chain systems, leaderboards, or future governance weight calculations.

---

## Error Codes

| Code | Constant | Cause |
|---|---|---|
| u100 | ERR-NOT-AUTHORIZED | Caller lacks permission for the operation |
| u101 | ERR-ALREADY-MEMBER | Address is already a guild member |
| u102 | ERR-NOT-MEMBER | Caller is not a guild member |
| u103 | ERR-PROPOSAL-NOT-FOUND | Proposal ID does not exist |
| u104 | ERR-ALREADY-VOTED | Member has already voted on this proposal |
| u105 | ERR-VOTING-CLOSED | Proposal is not in an active voting state |
| u106 | ERR-VOTING-OPEN | Voting window has not yet ended |
| u107 | ERR-PROPOSAL-FAILED | Proposal is not in PASSED status |
| u108 | ERR-PROPOSAL-ALREADY-EXECUTED | Proposal or mod has already been executed/approved |
| u109 | ERR-INVALID-PARAMETER | Referenced proposal is not of the expected type |
| u110 | ERR-EVENT-NOT-FOUND | Event ID does not exist |
| u111 | ERR-MOD-NOT-FOUND | Mod ID does not exist |
| u112 | ERR-INVALID-INPUT | A required input field is empty or out of bounds |
| u113 | ERR-EVENT-NOT-ACTIVE | Event is inactive or its end block has passed |
| u114 | ERR-ALREADY-REGISTERED | Member is already registered for this event |
| u115 | ERR-MOD-ALREADY-VOTED | Member has already voted on this mod |
| u116 | ERR-ALREADY-COMPLETED | Participant's event attendance is already marked complete |

---

## Deployment Guide

### Local Development with Clarinet

1. Start the Clarinet development environment:

```bash
cd ModGuild_contract
clarinet integrate
```

2. In a separate terminal, open the Clarinet console to interact with the contract:

```bash
clarinet console
```

3. Bootstrap initial gameplay parameters using the owner account:

```clarity
(contract-call? .ModGuild initialize-parameter "xp-multiplier" u1)
(contract-call? .ModGuild initialize-parameter "spawn-rate" u10)
(contract-call? .ModGuild initialize-parameter "max-level" u100)
```

### Testnet Deployment

1. Configure your deployer account in `settings/Testnet.toml`. Add your mnemonic or private key under the `[accounts.deployer]` section.

2. Deploy to testnet using Clarinet:

```bash
clarinet deployments apply --testnet
```

3. After deployment, call `initialize-parameter` from the deployer account to seed any required gameplay parameters before opening membership to the community.

4. Verify deployment by querying the contract:

```bash
clarinet deployments check --testnet
```

### Mainnet Deployment

1. Configure your deployer account in `settings/Mainnet.toml`.

2. Review the deployment plan generated by Clarinet:

```bash
clarinet deployments generate --mainnet
```

3. Apply the deployment:

```bash
clarinet deployments apply --mainnet
```

4. After confirming the contract is live on-chain, call `initialize-parameter` for each governance-controlled gameplay parameter. These initial values will be the baseline from which all future community governance proposals operate.

### Post-Deployment Checklist

- Confirm `get-member-count` returns `u0` (no members yet)
- Confirm `get-proposal-count` returns `u0`
- Confirm each parameter set via `initialize-parameter` is readable via `get-parameter`
- Announce the contract address and membership fee to the community
- Document the parameter keys your off-chain game engine reads so proposers know what to target

---

## Security Notes

**Contract Owner Privileges**
The contract owner (the deployer address, captured at deploy time as `CONTRACT-OWNER`) has two elevated capabilities: calling `initialize-parameter` to set initial parameter values, and deactivating any event. After initial setup is complete, the owner should refrain from using `initialize-parameter`, as all subsequent parameter changes should flow through governance proposals to preserve the decentralised nature of the system.

**Membership Fee is Non-Refundable**
Calling `leave-guild` removes the member record but does not return the 1 STX membership fee. There is no treasury withdrawal function in the current version of the contract. Ensure this is communicated clearly to prospective members before they join.

**No Treasury Withdrawal Mechanism**
The treasury balance accumulates indefinitely. There is no function to transfer STX out of the contract in this version. Any future upgrade that introduces a withdrawal function should require a governance proposal and be subject to community oversight.

**Voting is One Token, One Vote**
The current governance model gives each member exactly one vote per proposal regardless of their reputation or time of membership. This prevents plutocratic capture but means a large number of low-effort accounts could influence outcomes. Consider the implications for your community size and access control strategy when deciding whether to add economic barriers or stake-weighted voting in a future version.

**Proposal Finalization is Permissionless**
Any address (including non-members) can call `finalize-proposal` after the voting window closes. The result is deterministic based on recorded vote counts, so this does not introduce a trust assumption, but operators should be aware that proposals will be finalized as soon as someone calls the function.

**Block-Time Assumptions**
Voting duration is measured in blocks, not wall-clock time. The constant `VOTING-DURATION` is set to 1,440 blocks, assuming approximately 144 Stacks blocks per day. If block times deviate significantly from this average, the effective voting window will be shorter or longer than the intended 10 days.

**String Input Validation**
The contract validates that title, description, parameter-key, and version fields are non-empty but does not enforce content policies. Off-chain moderation or front-end validation should be used to prevent spam or abusive proposal content.

**Single-Vote Enforcement**
Both governance proposal votes and informal mod votes are enforced on-chain via maps keyed by `(proposal-id, voter)` and `(mod-id, voter)`. There is no way to change or retract a vote once cast.

**Clarity Language Safety**
Clarity is a decidable, non-Turing-complete language with no re-entrancy and no dynamic dispatch. All state changes in this contract are explicit and auditable. There are no external contract calls other than the native `stx-transfer?` for collecting membership fees.
