# CryptoLegacy Smart Contract

## Overview

CryptoLegacy is a Clarity smart contract that enables automated distribution of digital assets (STX tokens) to designated heirs upon death or prolonged inactivity. This contract provides a decentralized solution for digital inheritance, ensuring your cryptocurrency assets are transferred to your loved ones when you're no longer able to manage them.

## Features

- **Legacy Planning**: Create a comprehensive inheritance plan with multiple heirs
- **Percentage-Based Distribution**: Allocate specific percentages of your assets to each heir
- **Proof of Life**: Regular activity updates prevent premature distribution
- **Dual Trigger System**: Assets become claimable through verified death OR extended inactivity
- **Secure Claims**: Only designated heirs can claim their allocated inheritance
- **Flexible Management**: Add/remove heirs and withdraw funds while active

## How It Works

### For Legacy Owners

1. **Create Legacy**: Initialize your legacy plan using `create-legacy`
2. **Add Heirs**: Designate beneficiaries with `add-heir`, specifying their percentage share
3. **Deposit Assets**: Lock STX tokens using `deposit-stx`
4. **Stay Active**: Periodically call `update-activity` to prove you're alive
5. **Manage Plan**: Add/remove heirs or withdraw funds as needed

### For Heirs

1. **Wait for Trigger**: Inheritance becomes claimable when:
   - Owner is verified deceased by the authorized verifier, OR
   - Owner has been inactive for ~1 year (52,560 blocks)
2. **Claim Inheritance**: Call `claim-inheritance` with the owner's address
3. **Receive Assets**: Your allocated percentage is automatically transferred

## Contract Constants

| Constant | Description |
|----------|-------------|
| `inactivity-period` | 52,560 blocks (~1 year with 10-min blocks) |
| `verifier-address` | Authorized principal who can verify deaths |

## Public Functions

### Owner Functions

#### `create-legacy`
Initialize a new legacy plan.
```clarity
(create-legacy)
```
**Returns**: `(ok true)` on success

#### `add-heir`
Add a beneficiary with their inheritance percentage.
```clarity
(add-heir (heir principal) (percentage uint))
```
**Parameters**:
- `heir`: Principal address of the beneficiary
- `percentage`: Share of inheritance (0-100)

**Returns**: `(ok true)` on success

#### `deposit-stx`
Deposit STX tokens into your legacy.
```clarity
(deposit-stx (amount uint))
```
**Parameters**:
- `amount`: STX amount in microstacks (1 STX = 1,000,000 microstacks)

**Returns**: `(ok true)` on success

#### `update-activity`
Prove you're alive and reset the inactivity timer.
```clarity
(update-activity)
```
**Returns**: `(ok true)` on success

#### `remove-heir`
Remove a beneficiary from your legacy plan.
```clarity
(remove-heir (heir principal))
```
**Parameters**:
- `heir`: Principal address to remove

**Returns**: `(ok true)` on success

#### `withdraw-stx`
Withdraw STX from your legacy (only if not verified deceased).
```clarity
(withdraw-stx (amount uint))
```
**Parameters**:
- `amount`: STX amount to withdraw

**Returns**: `(ok true)` on success

### Heir Functions

#### `claim-inheritance`
Claim your allocated inheritance share.
```clarity
(claim-inheritance (owner principal))
```
**Parameters**:
- `owner`: Principal address of the legacy owner

**Returns**: `(ok uint)` with the claimed amount on success

### Verifier Functions

#### `verify-deceased`
Mark a legacy owner as deceased (verifier only).
```clarity
(verify-deceased (owner principal))
```
**Parameters**:
- `owner`: Principal address to verify as deceased

**Returns**: `(ok true)` on success

### Admin Functions

#### `set-verifier`
Update the authorized verifier address (contract owner only).
```clarity
(set-verifier (new-verifier principal))
```

#### `set-inactivity-period`
Update the inactivity period threshold (contract owner only).
```clarity
(set-inactivity-period (new-period uint))
```

## Read-Only Functions

#### `get-legacy`
Retrieve legacy information for an owner.
```clarity
(get-legacy (owner principal))
```

#### `get-heir-info`
Get information about a specific heir.
```clarity
(get-heir-info (owner principal) (heir principal))
```

#### `get-legacy-balance`
Check the STX balance locked in a legacy.
```clarity
(get-legacy-balance (owner principal))
```

#### `is-claimable`
Check if a legacy is currently claimable.
```clarity
(is-claimable (owner principal))
```

#### `get-verifier`
Get the current verifier address.
```clarity
(get-verifier)
```

#### `get-inactivity-period`
Get the current inactivity period in blocks.
```clarity
(get-inactivity-period)
```

## Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u100 | `err-owner-only` | Action restricted to contract owner |
| u101 | `err-not-found` | Legacy or heir not found |
| u102 | `err-unauthorized` | Caller not authorized for this action |
| u103 | `err-already-exists` | Legacy or heir already exists |
| u104 | `err-invalid-heir` | Invalid heir configuration |
| u105 | `err-not-verified` | Legacy not yet claimable |
| u106 | `err-too-early` | Action attempted too early |
| u107 | `err-already-claimed` | Inheritance already claimed |
| u108 | `err-no-balance` | Insufficient balance |

## Security Considerations

### Known Limitations

1. **Percentage Validation**: The contract does not enforce that total heir percentages equal 100%. Users must manually ensure proper allocation.

2. **Single Verifier**: The system relies on a single trusted verifier, creating a potential single point of failure.

3. **Race Conditions**: If total percentages exceed 100%, early claimants may drain the balance before others can claim.

4. **STX Only**: Contract currently only supports native STX tokens, not other token standards.

### Best Practices

- **Verify Percentages**: Ensure heir percentages total exactly 100%
- **Regular Activity**: Update activity at least once per year to prevent accidental distribution
- **Trusted Verifier**: The verifier role should be held by a reputable, long-term stable organization
- **Test Small First**: Start with a small deposit to understand the system before committing large amounts
- **Communicate**: Inform your heirs about their designation and how to claim

## Example Usage

### Setting Up a Legacy

```clarity
;; 1. Create your legacy plan
(contract-call? .cryptolegacy create-legacy)

;; 2. Add heirs
(contract-call? .cryptolegacy add-heir 'SP2J6Z... u50)  ;; 50% to first heir
(contract-call? .cryptolegacy add-heir 'SP3K7N... u30)  ;; 30% to second heir
(contract-call? .cryptolegacy add-heir 'SP1M4P... u20)  ;; 20% to third heir

;; 3. Deposit STX (10 STX = 10,000,000 microstacks)
(contract-call? .cryptolegacy deposit-stx u10000000)

;; 4. Periodically update activity (at least once per year)
(contract-call? .cryptolegacy update-activity)
```

### Claiming as an Heir

```clarity
;; Check if claimable
(contract-call? .cryptolegacy is-claimable 'SP1OWNER...)

;; Claim inheritance
(contract-call? .cryptolegacy claim-inheritance 'SP1OWNER...)
```

## Deployment

1. Deploy the contract to Stacks blockchain
2. Set an appropriate verifier address
3. Optionally adjust the inactivity period for your use case
4. Begin creating legacy plans

## License

This smart contract is provided as-is for educational and practical purposes. Review thoroughly and audit before using with significant assets.

## Support

For questions, issues, or contributions, please refer to the contract documentation or reach out to the development team.
