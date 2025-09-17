;; Temporal STX Escrow Protocol - Blockchain-Based Time-Delayed Payment System
;;
;; This protocol enables users to schedule STX token transfers for future execution at specific 
;; block heights, creating a trustless escrow system for time-delayed payments, automated 
;; salary distributions, savings plans, and conditional treasury operations. The system provides 
;; secure token locking with guaranteed execution timing, comprehensive transfer lifecycle 
;; management, and emergency administrative controls for institutional and personal use cases.

;; Error code definitions for system validation and user feedback
(define-constant ERR-UNAUTHORIZED-ACCESS (err u100))
(define-constant ERR-INVALID-EXECUTION-BLOCK (err u101))
(define-constant ERR-INSUFFICIENT-FUNDS (err u102))
(define-constant ERR-ESCROW-NOT-FOUND (err u103))
(define-constant ERR-ALREADY-PROCESSED (err u104))
(define-constant ERR-PREMATURE-EXECUTION (err u105))
(define-constant ERR-TOKEN-TRANSFER-FAILED (err u106))
(define-constant ERR-INVALID-BENEFICIARY (err u107))
(define-constant ERR-INVALID-ESCROW-ID (err u108))
(define-constant ERR-SELF-PAYMENT-FORBIDDEN (err u109))
(define-constant ERR-MEMO-TOO-LONG (err u110))

;; System configuration parameters
(define-constant minimum-delay-blocks u1)
(define-constant maximum-memo-characters u34)

;; Protocol governance and operational state
(define-data-var current-protocol-owner principal tx-sender)
(define-data-var escrow-counter uint u0)
(define-data-var system-maintenance-mode bool false)

;; Core escrow record structure containing all transfer details
(define-map scheduled-escrow-transfers
  { escrow-identifier: uint }
  {
    payment-sender: principal,
    payment-receiver: principal,
    escrowed-amount: uint,
    transfer-description: (optional (string-utf8 34)),
    unlock-block-height: uint,
    execution-completed: bool,
    escrow-creation-block: uint,
    escrow-creation-timestamp: uint
  }
)

;; User activity tracking for analytics and limits
(define-map user-escrow-statistics
  { account-holder: principal }
  { created-escrows: uint }
)

;; Administrative function to retrieve current protocol owner
(define-read-only (get-protocol-owner)
  (ok (var-get current-protocol-owner))
)

;; Transfer protocol ownership to new administrator with validation
(define-public (transfer-protocol-ownership (new-protocol-owner principal))
  (let ((existing-owner (var-get current-protocol-owner)))
    (asserts! (is-eq tx-sender existing-owner) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (is-some (to-consensus-buff? new-protocol-owner)) ERR-INVALID-BENEFICIARY)
    (asserts! (not (is-eq new-protocol-owner existing-owner)) ERR-SELF-PAYMENT-FORBIDDEN)
    
    (var-set current-protocol-owner new-protocol-owner)
    (ok true)
  )
)

;; Emergency system control for maintenance and security
(define-public (toggle-maintenance-mode)
  (let ((protocol-owner (var-get current-protocol-owner)))
    (asserts! (is-eq tx-sender protocol-owner) ERR-UNAUTHORIZED-ACCESS)
    (var-set system-maintenance-mode (not (var-get system-maintenance-mode)))
    (ok (var-get system-maintenance-mode))
  )
)

;; Check current operational status of the protocol
(define-read-only (get-system-status)
  (ok (not (var-get system-maintenance-mode)))
)

;; Retrieve total number of escrows created in the system
(define-read-only (get-total-escrow-count)
  (ok (var-get escrow-counter))
)

;; Verify if specific escrow exists in the system
(define-read-only (check-escrow-exists (escrow-identifier uint))
  (ok (is-some (map-get? scheduled-escrow-transfers { escrow-identifier: escrow-identifier })))
)

;; Get comprehensive escrow details by identifier
(define-read-only (get-escrow-details (escrow-identifier uint))
  (match (map-get? scheduled-escrow-transfers { escrow-identifier: escrow-identifier })
    escrow-data (ok escrow-data)
    ERR-ESCROW-NOT-FOUND
  )
)

;; Determine if escrow is ready for execution based on block height
(define-read-only (check-execution-eligibility (escrow-identifier uint))
  (match (map-get? scheduled-escrow-transfers { escrow-identifier: escrow-identifier })
    escrow-data 
      (ok (and 
        (not (get execution-completed escrow-data))
        (>= block-height (get unlock-block-height escrow-data))
        (not (var-get system-maintenance-mode))
      ))
    ERR-ESCROW-NOT-FOUND
  )
)

;; Check if escrow has been processed and executed
(define-read-only (get-processing-status (escrow-identifier uint))
  (match (map-get? scheduled-escrow-transfers { escrow-identifier: escrow-identifier })
    escrow-data (ok (get execution-completed escrow-data))
    ERR-ESCROW-NOT-FOUND
  )
)

;; Retrieve escrow information with sender authorization check
(define-read-only (get-sender-escrow-info (escrow-identifier uint) (requesting-principal principal))
  (match (map-get? scheduled-escrow-transfers { escrow-identifier: escrow-identifier })
    escrow-data 
      (if (is-eq (get payment-sender escrow-data) requesting-principal)
        (ok escrow-data)
        ERR-UNAUTHORIZED-ACCESS
      )
    ERR-ESCROW-NOT-FOUND
  )
)

;; Get user's total escrow creation count
(define-read-only (get-user-activity-summary (user-address principal))
  (match (map-get? user-escrow-statistics { account-holder: user-address })
    user-data (ok (get created-escrows user-data))
    (ok u0)
  )
)

;; Calculate remaining blocks until escrow execution
(define-read-only (get-remaining-blocks (escrow-identifier uint))
  (match (map-get? scheduled-escrow-transfers { escrow-identifier: escrow-identifier })
    escrow-data
      (let ((execution-block (get unlock-block-height escrow-data)))
        (if (>= block-height execution-block)
          (ok u0)
          (ok (- execution-block block-height))
        )
      )
    ERR-ESCROW-NOT-FOUND
  )
)

;; Create new time-locked STX escrow with comprehensive validation
(define-public (create-time-locked-escrow 
                (beneficiary-address principal) 
                (escrow-amount uint) 
                (delay-in-blocks uint) 
                (payment-memo (optional (string-utf8 34))))
  (let 
    (
      (escrow-creator tx-sender)
      (new-escrow-id (var-get escrow-counter))
      (execution-block-target (+ block-height delay-in-blocks))
      (current-block-height block-height)
      (user-current-count (default-to u0 
        (get created-escrows 
          (map-get? user-escrow-statistics { account-holder: escrow-creator }))))
      (validated-memo (if (is-some payment-memo)
                        (let ((memo-text (unwrap-panic payment-memo)))
                          (if (<= (len memo-text) maximum-memo-characters)
                            (some memo-text)
                            none))
                        none))
    )
    
    ;; System operational validation
    (asserts! (not (var-get system-maintenance-mode)) ERR-UNAUTHORIZED-ACCESS)
    
    ;; Input parameter validation
    (asserts! (is-some (to-consensus-buff? beneficiary-address)) ERR-INVALID-BENEFICIARY)
    (asserts! (not (is-eq beneficiary-address escrow-creator)) ERR-SELF-PAYMENT-FORBIDDEN)
    (asserts! (>= delay-in-blocks minimum-delay-blocks) ERR-INVALID-EXECUTION-BLOCK)
    (asserts! (> escrow-amount u0) ERR-INSUFFICIENT-FUNDS)
    (asserts! (>= (stx-get-balance escrow-creator) escrow-amount) ERR-INSUFFICIENT-FUNDS)
    
    ;; Memo length validation if provided
    (match payment-memo
      memo-string 
        (asserts! (<= (len memo-string) maximum-memo-characters) ERR-MEMO-TOO-LONG)
      true
    )
    
    ;; Lock STX tokens in contract escrow
    (try! (stx-transfer? escrow-amount escrow-creator (as-contract tx-sender)))
    
    ;; Store escrow record with complete metadata
    (map-set scheduled-escrow-transfers
      { escrow-identifier: new-escrow-id }
      {
        payment-sender: escrow-creator,
        payment-receiver: beneficiary-address,
        escrowed-amount: escrow-amount,
        transfer-description: validated-memo,
        unlock-block-height: execution-block-target,
        execution-completed: false,
        escrow-creation-block: current-block-height,
        escrow-creation-timestamp: burn-block-height
      }
    )
    
    ;; Update user activity statistics
    (map-set user-escrow-statistics
      { account-holder: escrow-creator }
      { created-escrows: (+ user-current-count u1) }
    )
    
    ;; Increment global escrow identifier counter
    (var-set escrow-counter (+ new-escrow-id u1))
    
    (ok new-escrow-id)
  )
)

;; Execute matured escrow transfer to beneficiary
(define-public (process-matured-escrow (escrow-identifier uint))
  (let ((total-escrows-created (var-get escrow-counter)))
    (asserts! (not (var-get system-maintenance-mode)) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (< escrow-identifier total-escrows-created) ERR-INVALID-ESCROW-ID)
    
    (let 
      (
        (escrow-record (unwrap! (map-get? scheduled-escrow-transfers { escrow-identifier: escrow-identifier }) ERR-ESCROW-NOT-FOUND))
        (payment-originator (get payment-sender escrow-record))
        (payment-destination (get payment-receiver escrow-record))
        (locked-token-amount (get escrowed-amount escrow-record))
        (already-executed (get execution-completed escrow-record))
        (unlock-block-requirement (get unlock-block-height escrow-record))
      )
      
      ;; Execution eligibility validation
      (asserts! (not already-executed) ERR-ALREADY-PROCESSED)
      (asserts! (>= block-height unlock-block-requirement) ERR-PREMATURE-EXECUTION)
      
      ;; Release escrowed tokens to beneficiary
      (try! (as-contract (stx-transfer? locked-token-amount tx-sender payment-destination)))
      
      ;; Mark escrow as successfully executed
      (map-set scheduled-escrow-transfers
        { escrow-identifier: escrow-identifier }
        (merge escrow-record { execution-completed: true })
      )
      
      (ok true)
    )
  )
)

;; Execute multiple escrows in single transaction for efficiency
(define-public (process-multiple-escrows (escrow-id-list (list 10 uint)))
  (let ((batch-results (map process-matured-escrow escrow-id-list)))
    (ok batch-results)
  )
)

;; Cancel pending escrow and refund original sender
(define-public (cancel-escrow-and-refund (escrow-identifier uint))
  (let ((total-escrows-created (var-get escrow-counter)))
    (asserts! (< escrow-identifier total-escrows-created) ERR-INVALID-ESCROW-ID)
    
    (let 
      (
        (escrow-record (unwrap! (map-get? scheduled-escrow-transfers { escrow-identifier: escrow-identifier }) ERR-ESCROW-NOT-FOUND))
        (payment-originator (get payment-sender escrow-record))
        (refund-amount (get escrowed-amount escrow-record))
        (already-executed (get execution-completed escrow-record))
        (protocol-owner (var-get current-protocol-owner))
      )
      
      ;; Authorization and execution status validation
      (asserts! (not already-executed) ERR-ALREADY-PROCESSED)
      (asserts! (or 
                 (is-eq tx-sender payment-originator)
                 (is-eq tx-sender protocol-owner)
                ) 
                ERR-UNAUTHORIZED-ACCESS)
      
      ;; Return escrowed funds to original sender
      (try! (as-contract (stx-transfer? refund-amount tx-sender payment-originator)))
      
      ;; Update escrow status to prevent reuse
      (map-set scheduled-escrow-transfers
        { escrow-identifier: escrow-identifier }
        (merge escrow-record { execution-completed: true })
      )
      
      (ok true)
    )
  )
)

;; Administrative emergency cancellation with override privileges
(define-public (emergency-escrow-cancellation (escrow-identifier uint))
  (let 
    (
      (protocol-owner (var-get current-protocol-owner))
      (total-escrows-created (var-get escrow-counter))
    )
    (asserts! (is-eq tx-sender protocol-owner) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (< escrow-identifier total-escrows-created) ERR-INVALID-ESCROW-ID)
    
    (let 
      (
        (escrow-record (unwrap! (map-get? scheduled-escrow-transfers { escrow-identifier: escrow-identifier }) ERR-ESCROW-NOT-FOUND))
        (payment-originator (get payment-sender escrow-record))
        (refund-amount (get escrowed-amount escrow-record))
        (already-executed (get execution-completed escrow-record))
      )
      
      (asserts! (not already-executed) ERR-ALREADY-PROCESSED)
      
      ;; Execute administrative refund override
      (try! (as-contract (stx-transfer? refund-amount tx-sender payment-originator)))
      
      ;; Update escrow execution status
      (map-set scheduled-escrow-transfers
        { escrow-identifier: escrow-identifier }
        (merge escrow-record { execution-completed: true })
      )
      
      (ok true)
    )
  )
)

;; Initialize protocol with default configuration
(begin
  (var-set current-protocol-owner tx-sender)
  (var-set escrow-counter u0)
  (var-set system-maintenance-mode false)
)