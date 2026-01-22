;; WhistleVote - Anonymous Feedback & Survey Platform
;; Enables organizations to collect sensitive feedback with verified participation but complete anonymity

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-already-voted (err u103))
(define-constant err-survey-closed (err u104))
(define-constant err-invalid-participant (err u105))
(define-constant err-survey-not-active (err u106))

;; Data Variables
(define-data-var survey-nonce uint u0)

;; Data Maps
;; Survey structure
(define-map surveys
    uint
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
)

;; Participant eligibility for each survey
(define-map survey-participants
    {survey-id: uint, participant: principal}
    {eligible: bool, has-responded: bool}
)

;; Anonymous response tracking using hash
(define-map response-hashes
    {survey-id: uint, response-hash: (buff 32)}
    {submitted-at: uint}
)

;; Survey responses count
(define-map survey-question-responses
    {survey-id: uint, question-id: uint, response-value: uint}
    {count: uint}
)

;; Public Functions

;; Create a new survey
(define-public (create-survey (title (string-ascii 100)) (description (string-ascii 500)) (is-anonymous bool))
    (let
        (
            (survey-id (var-get survey-nonce))
        )
        (map-set surveys survey-id
            {
                org-admin: tx-sender,
                title: title,
                description: description,
                is-active: true,
                created-at: stacks-block-height,
                closed-at: none,
                total-responses: u0,
                is-anonymous: is-anonymous
            }
        )
        (var-set survey-nonce (+ survey-id u1))
        (ok survey-id)
    )
)

;; Add eligible participants to a survey (batch)
(define-public (add-participants (survey-id uint) (participants (list 100 principal)))
    (let
        (
            (survey (unwrap! (map-get? surveys survey-id) err-not-found))
        )
        (asserts! (is-eq tx-sender (get org-admin survey)) err-unauthorized)
        (ok (fold add-participant-fold participants survey-id))
    )
)

;; Helper fold function to add participants
(define-private (add-participant-fold (participant principal) (survey-id uint))
    (begin
        (map-set survey-participants
            {survey-id: survey-id, participant: participant}
            {eligible: true, has-responded: false}
        )
        survey-id
    )
)

;; Add a single participant

;; Add a single participant (more practical)
(define-public (add-participant (survey-id uint) (participant principal))
    (let
        (
            (survey (unwrap! (map-get? surveys survey-id) err-not-found))
        )
        (asserts! (is-eq tx-sender (get org-admin survey)) err-unauthorized)
        (map-set survey-participants
            {survey-id: survey-id, participant: participant}
            {eligible: true, has-responded: false}
        )
        (ok true)
    )
)

;; Submit anonymous response
(define-public (submit-response (survey-id uint) (response-hash (buff 32)) (question-id uint) (response-value uint))
    (let
        (
            (survey (unwrap! (map-get? surveys survey-id) err-not-found))
            (participant-data (unwrap! (map-get? survey-participants {survey-id: survey-id, participant: tx-sender}) err-invalid-participant))
        )
        ;; Verify survey is active
        (asserts! (get is-active survey) err-survey-not-active)
        
        ;; Verify participant is eligible
        (asserts! (get eligible participant-data) err-invalid-participant)
        
        ;; Verify participant hasn't already responded
        (asserts! (not (get has-responded participant-data)) err-already-voted)
        
        ;; Mark participant as responded (but don't link response to them)
        (map-set survey-participants
            {survey-id: survey-id, participant: tx-sender}
            {eligible: true, has-responded: true}
        )
        
        ;; Store anonymous response hash
        (map-set response-hashes
            {survey-id: survey-id, response-hash: response-hash}
            {submitted-at: stacks-block-height}
        )
        
        ;; Increment response count for this question/value
        (let
            (
                (current-count (default-to u0 (get count (map-get? survey-question-responses {survey-id: survey-id, question-id: question-id, response-value: response-value}))))
            )
            (map-set survey-question-responses
                {survey-id: survey-id, question-id: question-id, response-value: response-value}
                {count: (+ current-count u1)}
            )
        )
        
        ;; Update total responses
        (map-set surveys survey-id
            (merge survey {total-responses: (+ (get total-responses survey) u1)})
        )
        
        (ok true)
    )
)

;; Close a survey
(define-public (close-survey (survey-id uint))
    (let
        (
            (survey (unwrap! (map-get? surveys survey-id) err-not-found))
        )
        (asserts! (is-eq tx-sender (get org-admin survey)) err-unauthorized)
        (asserts! (get is-active survey) err-survey-closed)
        
        (map-set surveys survey-id
            (merge survey {is-active: false, closed-at: (some stacks-block-height)})
        )
        (ok true)
    )
)

;; Read-only functions

;; Get survey details
(define-read-only (get-survey (survey-id uint))
    (ok (map-get? surveys survey-id))
)

;; Check if participant is eligible
(define-read-only (is-participant-eligible (survey-id uint) (participant principal))
    (ok (get eligible (default-to {eligible: false, has-responded: false} 
        (map-get? survey-participants {survey-id: survey-id, participant: participant}))))
)

;; Check if participant has responded
(define-read-only (has-participant-responded (survey-id uint) (participant principal))
    (ok (get has-responded (default-to {eligible: false, has-responded: false} 
        (map-get? survey-participants {survey-id: survey-id, participant: participant}))))
)

;; Get response count for a specific question/value
(define-read-only (get-response-count (survey-id uint) (question-id uint) (response-value uint))
    (ok (get count (default-to {count: u0} 
        (map-get? survey-question-responses {survey-id: survey-id, question-id: question-id, response-value: response-value}))))
)

;; Verify a response hash exists (without revealing who submitted it)
(define-read-only (verify-response-hash (survey-id uint) (response-hash (buff 32)))
    (ok (is-some (map-get? response-hashes {survey-id: survey-id, response-hash: response-hash})))
)