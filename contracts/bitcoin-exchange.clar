;; title: BEX - Bitcoin Exchange Protocol
;; version: 1.0.0
;; summary: Decentralized Bitcoin derivatives trading platform
;; description: A comprehensive protocol for creating, trading, and exercising Bitcoin options on Stacks

;; Constants
(define-constant PROTOCOL-ADMIN tx-sender)
(define-constant ERR-COVENANT-EXPIRED (err u1))
(define-constant ERR-INVALID-QUANTUM (err u2))
(define-constant ERR-FORBIDDEN-ACCESS (err u3))
(define-constant ERR-COVENANT-MISSING (err u4))
(define-constant ERR-VAULT-DEPLETED (err u5))
(define-constant ERR-COVENANT-FULFILLED (err u6))
(define-constant ERR-ORACLE-MISMATCH (err u7))
(define-constant ERR-COVENANT-DORMANT (err u8))

;; Covenant Types
(define-constant ASCENSION u1)
(define-constant DESCENT u2)

;; Data Maps
(define-map SatoshiVaults 
    { custodian: principal }
    { quantum: uint }
)

(define-map Covenants
    { covenant-id: uint }
    {
        architect: principal,
        beneficiary: (optional principal),
        covenant-type: uint,
        threshold-price: uint,
        tribute: uint,
        terminus: uint,
        satoshi-quantum: uint,
        is-sovereign: bool,
        is-fulfilled: bool,
        genesis-height: uint
    }
)

(define-map ParticipantCovenants
    { participant: principal }
    { architected: (list 20 uint), acquired: (list 20 uint) }
)

;; Data Variables
(define-data-var next-covenant-id uint u0)
(define-data-var oracle-consensus uint u0)

;; Authorization
(define-private (is-protocol-admin)
    (is-eq tx-sender PROTOCOL-ADMIN)
)

;; Satoshi Vault Management
(define-public (deposit-satoshis (quantum uint))
    (let
        ((custodian tx-sender)
         (current-vault (default-to { quantum: u0 } (map-get? SatoshiVaults { custodian: custodian }))))
        (map-set SatoshiVaults
            { custodian: custodian }
            { quantum: (+ quantum (get quantum current-vault)) })
        (ok true)
    )
)

(define-public (withdraw-satoshis (quantum uint))
    (let
        ((custodian tx-sender)
         (current-vault (default-to { quantum: u0 } (map-get? SatoshiVaults { custodian: custodian }))))
        (asserts! (>= (get quantum current-vault) quantum) ERR-VAULT-DEPLETED)
        (map-set SatoshiVaults
            { custodian: custodian }
            { quantum: (- (get quantum current-vault) quantum) })
        (ok true)
    )
)

(define-private (transfer-satoshis (from principal) (to principal) (quantum uint))
    (let
        ((from-vault (default-to { quantum: u0 } (map-get? SatoshiVaults { custodian: from })))
         (to-vault (default-to { quantum: u0 } (map-get? SatoshiVaults { custodian: to }))))
        (asserts! (>= (get quantum from-vault) quantum) ERR-VAULT-DEPLETED)
        (map-set SatoshiVaults
            { custodian: from }
            { quantum: (- (get quantum from-vault) quantum) })
        (map-set SatoshiVaults
            { custodian: to }
            { quantum: (+ quantum (get quantum to-vault)) })
        (ok true)
    )
)

(define-private (update-participant-covenants (participant principal) (covenant-id uint) (is-architect bool))
    (let
        ((participant-covenants (default-to 
            { architected: (list ), acquired: (list ) }
            (map-get? ParticipantCovenants { participant: participant }))))
        (if is-architect
            (ok (map-set ParticipantCovenants
                { participant: participant }
                { architected: (unwrap! (as-max-len? (append (get architected participant-covenants) covenant-id) u20) ERR-FORBIDDEN-ACCESS),
                  acquired: (get acquired participant-covenants) }))
            (ok (map-set ParticipantCovenants
                { participant: participant }
                { architected: (get architected participant-covenants),
                  acquired: (unwrap! (as-max-len? (append (get acquired participant-covenants) covenant-id) u20) ERR-FORBIDDEN-ACCESS) })))
    )
)

;; Covenant Management
(define-public (forge-covenant 
    (covenant-type uint)
    (threshold-price uint)
    (tribute uint)
    (terminus uint)
    (satoshi-quantum uint))
    (let
        ((covenant-id (+ (var-get next-covenant-id) u1))
         (architect tx-sender)
         (current-vault (default-to { quantum: u0 } (map-get? SatoshiVaults { custodian: architect }))))
        
        ;; Validate inputs
        (asserts! (or (is-eq covenant-type ASCENSION) (is-eq covenant-type DESCENT)) ERR-INVALID-QUANTUM)
        (asserts! (> threshold-price u0) ERR-ORACLE-MISMATCH)
        (asserts! (> tribute u0) ERR-ORACLE-MISMATCH)
        (asserts! (> terminus block-height) ERR-COVENANT-EXPIRED)
        (asserts! (> satoshi-quantum u0) ERR-INVALID-QUANTUM)
        
        ;; For ASCENSION covenants, ensure architect has enough satoshis
        (asserts! (if (is-eq covenant-type ASCENSION)
            (>= (get quantum current-vault) satoshi-quantum)
            true) ERR-VAULT-DEPLETED)
        
        ;; Create covenant
        (map-set Covenants
            { covenant-id: covenant-id }
            {
                architect: architect,
                beneficiary: none,
                covenant-type: covenant-type,
                threshold-price: threshold-price,
                tribute: tribute,
                terminus: terminus,
                satoshi-quantum: satoshi-quantum,
                is-sovereign: true,
                is-fulfilled: false,
                genesis-height: block-height
            })
        
        ;; Lock satoshis for ASCENSION covenants and update state
        (match (if (is-eq covenant-type ASCENSION)
                (transfer-satoshis architect (as-contract tx-sender) satoshi-quantum)
                (ok true))
            success (begin
                (var-set next-covenant-id covenant-id)
                (try! (update-participant-covenants architect covenant-id true))
                (ok covenant-id))
            error (err error))
    )
)

(define-public (acquire-covenant (covenant-id uint))
    (let
        ((covenant (unwrap! (map-get? Covenants { covenant-id: covenant-id }) ERR-COVENANT-MISSING))
         (beneficiary tx-sender))
        
        ;; Validate covenant state
        (asserts! (get is-sovereign covenant) ERR-COVENANT-DORMANT)
        (asserts! (is-none (get beneficiary covenant)) ERR-COVENANT-FULFILLED)
        (asserts! (< block-height (get terminus covenant)) ERR-COVENANT-EXPIRED)
        
        ;; Transfer tribute from beneficiary to architect
        (try! (stx-transfer? (get tribute covenant) beneficiary (get architect covenant)))
        
        ;; Update covenant with beneficiary
        (map-set Covenants
            { covenant-id: covenant-id }
            (merge covenant { beneficiary: (some beneficiary) }))
        
        ;; Update participant covenants
        (try! (update-participant-covenants beneficiary covenant-id false))
        (ok true)
    )
)

(define-public (execute-covenant (covenant-id uint))
    (let
        ((covenant (unwrap! (map-get? Covenants { covenant-id: covenant-id }) ERR-COVENANT-MISSING))
         (executor tx-sender))
        
        ;; Validate covenant state
        (asserts! (is-eq (some executor) (get beneficiary covenant)) ERR-FORBIDDEN-ACCESS)
        (asserts! (not (get is-fulfilled covenant)) ERR-COVENANT-FULFILLED)
        (asserts! (< block-height (get terminus covenant)) ERR-COVENANT-EXPIRED)
        
        ;; Execute based on covenant type
        (if (is-eq (get covenant-type covenant) ASCENSION)
            (try! (execute-ascension covenant executor))
            (try! (execute-descent covenant executor)))
        
        ;; Update covenant state
        (map-set Covenants
            { covenant-id: covenant-id }
            (merge covenant { is-fulfilled: true }))
        (ok true)
    )
)

;; Private helper functions
(define-private (execute-ascension
    (covenant {
        architect: principal,
        beneficiary: (optional principal),
        covenant-type: uint,
        threshold-price: uint,
        tribute: uint,
        terminus: uint,
        satoshi-quantum: uint,
        is-sovereign: bool,
        is-fulfilled: bool,
        genesis-height: uint
    })
    (executor principal))
    (let
        ((settlement-amount (* (get threshold-price covenant) (get satoshi-quantum covenant))))
        ;; Transfer settlement from executor to architect
        (try! (stx-transfer? settlement-amount executor (get architect covenant)))
        ;; Transfer satoshis from contract to executor
        (as-contract (transfer-satoshis tx-sender executor (get satoshi-quantum covenant)))
    )
)

(define-private (execute-descent
    (covenant {
        architect: principal,
        beneficiary: (optional principal),
        covenant-type: uint,
        threshold-price: uint,
        tribute: uint,
        terminus: uint,
        satoshi-quantum: uint,
        is-sovereign: bool,
        is-fulfilled: bool,
        genesis-height: uint
    })
    (executor principal))
    (let
        ((settlement-amount (* (get threshold-price covenant) (get satoshi-quantum covenant))))
        ;; Transfer settlement from architect to executor
        (try! (stx-transfer? settlement-amount (get architect covenant) executor))
        ;; Transfer satoshis from contract to architect
        (as-contract (transfer-satoshis tx-sender (get architect covenant) (get satoshi-quantum covenant)))
    )
)

;; Read-only functions
(define-read-only (get-covenant (covenant-id uint))
    (map-get? Covenants { covenant-id: covenant-id })
)

(define-read-only (get-satoshi-vault (custodian principal))
    (default-to { quantum: u0 }
        (map-get? SatoshiVaults { custodian: custodian }))
)

(define-read-only (get-participant-covenants (participant principal))
    (default-to
        { architected: (list ), acquired: (list ) }
        (map-get? ParticipantCovenants { participant: participant }))
)

;; Oracle functions
(define-public (set-oracle-consensus (price uint))
    (begin
        (asserts! (is-protocol-admin) ERR-FORBIDDEN-ACCESS)
        (var-set oracle-consensus price)
        (ok true))
)

(define-read-only (get-oracle-consensus)
    (var-get oracle-consensus)
)