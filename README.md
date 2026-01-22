# WhistleVote Smart Contract

## Overview

WhistleVote is a decentralized anonymous feedback and survey platform built on the Stacks blockchain using Clarity smart contracts. It enables organizations to collect sensitive employee feedback, satisfaction surveys, and whistleblower reports while maintaining **complete respondent anonymity** with **verified participation**.

## Key Features

### 🔒 **Privacy-First Design**
- Complete anonymity for respondents
- Cryptographic hash-based response storage
- No direct link between participant identity and response content
- Response verification without identity disclosure

### ✅ **Verified Participation**
- Eligibility verification system
- One response per participant per survey
- Prevention of duplicate submissions
- Participant authentication without compromising anonymity

### 📊 **Aggregated Results**
- Real-time response counting
- Question and value-based aggregation
- Statistical data without individual tracking
- Tamper-proof on-chain storage

### 🏢 **Organizational Control**
- Admin-controlled survey creation
- Flexible participant management
- Survey lifecycle management (open/close)
- Customizable survey parameters

## Architecture

### Data Structures

**Surveys**
```clarity
{
    org-admin: principal,
    title: (string-ascii 100),
    description: (string-ascii 500),
    is-active: bool,
    created-at: uint,
    closed-at: (optional uint),
    total-responses: uint,
    is-anonymous: bool
}
```

**Survey Participants**
```clarity
{
    survey-id: uint,
    participant: principal
} → {
    eligible: bool,
    has-responded: bool
}
```

**Response Hashes** (Anonymous Storage)
```clarity
{
    survey-id: uint,
    response-hash: (buff 32)
} → {
    submitted-at: uint
}
```

**Aggregated Responses**
```clarity
{
    survey-id: uint,
    question-id: uint,
    response-value: uint
} → {
    count: uint
}
```

## Functions

### Public Functions

#### `create-survey`
Creates a new survey.

**Parameters:**
- `title` (string-ascii 100): Survey title
- `description` (string-ascii 500): Survey description
- `is-anonymous` (bool): Whether the survey is anonymous

**Returns:** Survey ID (uint)

**Example:**
```clarity
(contract-call? .whistlevote create-survey 
    "Q4 Employee Satisfaction" 
    "Anonymous survey to gauge employee satisfaction and collect feedback"
    true)
```

---

#### `add-participant`
Adds a single eligible participant to a survey.

**Parameters:**
- `survey-id` (uint): The survey ID
- `participant` (principal): The participant's principal address

**Returns:** `(ok true)` on success

**Authorization:** Only survey admin

**Example:**
```clarity
(contract-call? .whistlevote add-participant 
    u0 
    'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)
```

---

#### `add-participants`
Adds multiple eligible participants to a survey (batch operation).

**Parameters:**
- `survey-id` (uint): The survey ID
- `participants` (list 100 principal): List of participant principal addresses

**Returns:** Survey ID

**Authorization:** Only survey admin

**Example:**
```clarity
(contract-call? .whistlevote add-participants 
    u0 
    (list 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM
          'ST2CY5V39NHDPWSXMW9QDT3HC3GD6Q6XX4CFRK9AG))
```

---

#### `submit-response`
Submits an anonymous response to a survey.

**Parameters:**
- `survey-id` (uint): The survey ID
- `response-hash` (buff 32): Cryptographic hash of the response
- `question-id` (uint): Question identifier
- `response-value` (uint): Response value (e.g., rating 1-5)

**Returns:** `(ok true)` on success

**Requirements:**
- Caller must be an eligible participant
- Survey must be active
- Participant must not have already responded

**Example:**
```clarity
(contract-call? .whistlevote submit-response 
    u0 
    0x1234567890abcdef1234567890abcdef1234567890abcdef1234567890abcdef
    u1
    u5)
```

---

#### `close-survey`
Closes a survey, preventing new responses.

**Parameters:**
- `survey-id` (uint): The survey ID

**Returns:** `(ok true)` on success

**Authorization:** Only survey admin

**Example:**
```clarity
(contract-call? .whistlevote close-survey u0)
```

---

### Read-Only Functions

#### `get-survey`
Retrieves survey details.

**Parameters:**
- `survey-id` (uint): The survey ID

**Returns:** Survey data or none

---

#### `is-participant-eligible`
Checks if a participant is eligible for a survey.

**Parameters:**
- `survey-id` (uint): The survey ID
- `participant` (principal): The participant's principal address

**Returns:** `(ok true)` or `(ok false)`

---

#### `has-participant-responded`
Checks if a participant has already responded to a survey.

**Parameters:**
- `survey-id` (uint): The survey ID
- `participant` (principal): The participant's principal address

**Returns:** `(ok true)` or `(ok false)`

---

#### `get-response-count`
Gets the aggregated count for a specific question/value combination.

**Parameters:**
- `survey-id` (uint): The survey ID
- `question-id` (uint): Question identifier
- `response-value` (uint): Response value

**Returns:** Count of responses

**Example:**
```clarity
(contract-call? .whistlevote get-response-count u0 u1 u5)
;; Returns how many people selected value 5 for question 1
```

---

#### `verify-response-hash`
Verifies if a response hash exists without revealing the respondent.

**Parameters:**
- `survey-id` (uint): The survey ID
- `response-hash` (buff 32): The response hash to verify

**Returns:** `(ok true)` if exists, `(ok false)` otherwise

---

## Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u100 | `err-owner-only` | Action requires contract owner |
| u101 | `err-not-found` | Survey not found |
| u102 | `err-unauthorized` | Unauthorized action |
| u103 | `err-already-voted` | Participant already responded |
| u104 | `err-survey-closed` | Survey is closed |
| u105 | `err-invalid-participant` | Participant not eligible |
| u106 | `err-survey-not-active` | Survey is not active |

## Usage Workflow

### For Organizations (Survey Administrators)

1. **Create Survey**
   ```clarity
   (contract-call? .whistlevote create-survey 
       "Workplace Safety Concerns" 
       "Anonymous survey for safety feedback"
       true)
   ```

2. **Add Eligible Participants**
   ```clarity
   (contract-call? .whistlevote add-participant u0 'ST1...)
   ```

3. **Monitor Responses** (Aggregated Data)
   ```clarity
   (contract-call? .whistlevote get-response-count u0 u1 u4)
   ```

4. **Close Survey When Complete**
   ```clarity
   (contract-call? .whistlevote close-survey u0)
   ```

### For Participants (Employees/Respondents)

1. **Check Eligibility**
   ```clarity
   (contract-call? .whistlevote is-participant-eligible u0 tx-sender)
   ```

2. **Generate Response Hash** (Off-chain)
   - Create your response data
   - Hash it using SHA256 or similar
   - This ensures anonymity

3. **Submit Response**
   ```clarity
   (contract-call? .whistlevote submit-response 
       u0 
       0xYOUR_RESPONSE_HASH
       u1
       u3)
   ```

## Privacy Guarantees

### What is Anonymous
- ✅ Response content
- ✅ Individual response values
- ✅ Link between participant and specific answers
- ✅ Order of responses

### What is Tracked
- ✅ Who is eligible to participate
- ✅ Whether someone has responded (not what they said)
- ✅ Aggregated statistics (e.g., "15 people rated 5/5")
- ✅ Total number of responses

## Use Cases

### 1. **Whistleblower Reports**
- Employees can report misconduct anonymously
- Organization knows report is from verified employee
- Complete protection of whistleblower identity

### 2. **Employee Satisfaction Surveys**
- Honest feedback without fear of retaliation
- Verified participation prevents spam
- Aggregated results for actionable insights

### 3. **Sensitive HR Feedback**
- Workplace culture assessments
- Management evaluation
- Diversity and inclusion feedback

### 4. **Compliance Reporting**
- Anonymous ethics violation reporting
- Safety concern submissions
- Policy violation notifications

## Security Considerations

### Response Hash Generation
The response hash should be generated off-chain to prevent on-chain observation. Recommended approach:

```javascript
// Example: Generate response hash (off-chain)
const crypto = require('crypto');

const responseData = {
    surveyId: 0,
    answers: [
        { questionId: 1, value: 5 },
        { questionId: 2, value: 4 }
    ],
    timestamp: Date.now(),
    salt: crypto.randomBytes(32).toString('hex') // Add randomness
};

const responseHash = crypto
    .createHash('sha256')
    .update(JSON.stringify(responseData))
    .digest();
```

### Best Practices

1. **Always add salt** to response hashes to prevent rainbow table attacks
2. **Use HTTPS** for any frontend interfaces
3. **Store detailed responses off-chain** if needed, only submit aggregated values on-chain
4. **Educate participants** about the anonymity guarantees
5. **Regular audits** of participant lists and survey configurations

## Deployment

### Prerequisites
- Stacks wallet with STX for transaction fees
- Clarinet for local testing (optional)

### Deployment Steps

1. **Local Testing with Clarinet**
   ```bash
   clarinet check
   clarinet test
   ```

2. **Deploy to Testnet**
   ```bash
   clarinet deploy --testnet
   ```

3. **Deploy to Mainnet**
   ```bash
   clarinet deploy --mainnet
   ```

## Testing

### Unit Tests
```clarity
;; Test survey creation
(contract-call? .whistlevote create-survey "Test Survey" "Description" true)

;; Test participant addition
(contract-call? .whistlevote add-participant u0 'ST1...)

;; Test response submission
(contract-call? .whistlevote submit-response u0 0xHASH u1 u5)

;; Verify can't vote twice
(contract-call? .whistlevote submit-response u0 0xHASH u1 u4)
;; Should return err-already-voted
```

## Limitations

- Maximum 100 participants per batch addition
- Survey titles limited to 100 ASCII characters
- Survey descriptions limited to 500 ASCII characters
- Response hashes must be exactly 32 bytes

## Future Enhancements

- Multi-question survey support in single transaction
- Time-bounded surveys (auto-close)
- Weighted responses
- Survey templates
- Anonymous commenting with moderation
- Integration with off-chain storage (IPFS) for detailed feedback

## Contributing

Contributions are welcome! Please ensure:
- Code follows Clarity best practices
- All functions are properly documented
- Security considerations are addressed
- Tests are included for new features

## License

This smart contract is provided as-is for educational and organizational use.

## Support

For questions, issues, or feature requests, please open an issue in the repository.