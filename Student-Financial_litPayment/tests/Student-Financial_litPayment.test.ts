import { describe, it, expect, beforeEach } from 'vitest';
import { Clarinet, Tx, Chain, Account, types } from '@hirosystems/clarinet-sdk';

const CONTRACT_NAME = 'student-financial-literacy-payment';

describe('Student Financial Literacy Payment App', () => {
  let deployer, student1, student2, institution;
  let chain;

  beforeEach(() => {
    const accounts = Clarinet.getAccounts();
    deployer = accounts[0];
    student1 = accounts[1];
    student2 = accounts[2];
    institution = accounts[3];
    chain = new Chain();
  });

  describe('Student Registration', () => {
    it('should successfully register a new student', () => {
      const block = chain.mineBlock([
        Tx.contractCall(
          CONTRACT_NAME,
          'register-student',
          [
            types.ascii('John Doe'),
            types.ascii('john.doe@university.edu')
          ],
          student1.address
        )
      ]);

      expect(block.receipts).toHaveLength(1);
      expect(block.receipts[0].result).toEqual(types.ok(types.uint(1)));
    });

    it('should prevent duplicate student registration', () => {
      // First registration
      chain.mineBlock([
        Tx.contractCall(
          CONTRACT_NAME,
          'register-student',
          [
            types.ascii('John Doe'),
            types.ascii('john.doe@university.edu')
          ],
          student1.address
        )
      ]);

      // Attempt duplicate registration
      const block = chain.mineBlock([
        Tx.contractCall(
          CONTRACT_NAME,
          'register-student',
          [
            types.ascii('John Doe Again'),
            types.ascii('john.another@university.edu')
          ],
          student1.address
        )
      ]);

      expect(block.receipts[0].result).toEqual(types.err(types.uint(105))); // err-already-exists
    });
  });

  describe('Fund Management', () => {
    beforeEach(() => {
      // Register student first
      chain.mineBlock([
        Tx.contractCall(
          CONTRACT_NAME,
          'register-student',
          [
            types.ascii('Alice Smith'),
            types.ascii('alice.smith@university.edu')
          ],
          student1.address
        )
      ]);
    });

    it('should allow students to deposit funds', () => {
      const block = chain.mineBlock([
        Tx.contractCall(
          CONTRACT_NAME,
          'deposit-funds',
          [types.uint(1000)],
          student1.address
        )
      ]);

      expect(block.receipts[0].result).toEqual(types.ok(types.uint(1))); // transaction ID
    });

    it('should reject zero amount deposits', () => {
      const block = chain.mineBlock([
        Tx.contractCall(
          CONTRACT_NAME,
          'deposit-funds',
          [types.uint(0)],
          student1.address
        )
      ]);

      expect(block.receipts[0].result).toEqual(types.err(types.uint(104))); // err-invalid-amount
    });

    it('should allow payments when sufficient funds available', () => {
      // First deposit funds
      chain.mineBlock([
        Tx.contractCall(
          CONTRACT_NAME,
          'deposit-funds',
          [types.uint(1000)],
          student1.address
        )
      ]);

      // Then make a payment
      const block = chain.mineBlock([
        Tx.contractCall(
          CONTRACT_NAME,
          'make-payment',
          [
            types.uint(250),
            types.ascii('textbooks'),
            types.ascii('Computer Science textbooks')
          ],
          student1.address
        )
      ]);

      expect(block.receipts[0].result).toEqual(types.ok(types.uint(2))); // transaction ID
    });

    it('should reject payments when insufficient funds', () => {
      const block = chain.mineBlock([
        Tx.contractCall(
          CONTRACT_NAME,
          'make-payment',
          [
            types.uint(500),
            types.ascii('tuition'),
            types.ascii('Semester tuition payment')
          ],
          student1.address
        )
      ]);

      expect(block.receipts[0].result).toEqual(types.err(types.uint(102))); // err-insufficient-funds
    });
  });

  describe('Budget Management', () => {
    beforeEach(() => {
      // Register student and deposit funds
      chain.mineBlock([
        Tx.contractCall(
          CONTRACT_NAME,
          'register-student',
          [
            types.ascii('Bob Johnson'),
            types.ascii('bob.johnson@university.edu')
          ],
          student1.address
        )
      ]);

      chain.mineBlock([
        Tx.contractCall(
          CONTRACT_NAME,
          'deposit-funds',
          [types.uint(2000)],
          student1.address
        )
      ]);
    });

    it('should allow setting monthly budget', () => {
      const block = chain.mineBlock([
        Tx.contractCall(
          CONTRACT_NAME,
          'set-monthly-budget',
          [types.uint(800)],
          student1.address
        )
      ]);

      expect(block.receipts[0].result).toEqual(types.ok(types.uint(800)));
    });

    it('should allow setting category-specific budgets', () => {
      const block = chain.mineBlock([
        Tx.contractCall(
          CONTRACT_NAME,
          'set-category-budget',
          [
            types.ascii('food'),
            types.uint(300)
          ],
          student1.address
        )
      ]);

      expect(block.receipts[0].result).toEqual(types.ok(types.uint(300)));
    });

    it('should reject zero budget amounts', () => {
      const block = chain.mineBlock([
        Tx.contractCall(
          CONTRACT_NAME,
          'set-monthly-budget',
          [types.uint(0)],
          student1.address
        )
      ]);

      expect(block.receipts[0].result).toEqual(types.err(types.uint(104))); // err-invalid-amount
    });
  });

  describe('Financial Literacy Tracking', () => {
    beforeEach(() => {
      // Register student
      chain.mineBlock([
        Tx.contractCall(
          CONTRACT_NAME,
          'register-student',
          [
            types.ascii('Carol Williams'),
            types.ascii('carol.williams@university.edu')
          ],
          student1.address
        )
      ]);
    });

    it('should allow completing literacy modules', () => {
      const block = chain.mineBlock([
        Tx.contractCall(
          CONTRACT_NAME,
          'complete-literacy-module',
          [
            types.ascii('budgeting-basics'),
            types.uint(85)
          ],
          student1.address
        )
      ]);

      expect(block.receipts[0].result).toEqual(types.ok(types.uint(85)));
    });

    it('should track multiple module completions', () => {
      // Complete first module
      chain.mineBlock([
        Tx.contractCall(
          CONTRACT_NAME,
          'complete-literacy-module',
          [
            types.ascii('budgeting-basics'),
            types.uint(85)
          ],
          student1.address
        )
      ]);

      // Complete second module
      const block = chain.mineBlock([
        Tx.contractCall(
          CONTRACT_NAME,
          'complete-literacy-module',
          [
            types.ascii('investment-fundamentals'),
            types.uint(92)
          ],
          student1.address
        )
      ]);

      expect(block.receipts[0].result).toEqual(types.ok(types.uint(92)));
    });
  });

  describe('Payment Requests', () => {
    beforeEach(() => {
      // Register student
      chain.mineBlock([
        Tx.contractCall(
          CONTRACT_NAME,
          'register-student',
          [
            types.ascii('David Brown'),
            types.ascii('david.brown@university.edu')
          ],
          student1.address
        )
      ]);
    });

    it('should allow creating payment requests to institutions', () => {
      const block = chain.mineBlock([
        Tx.contractCall(
          CONTRACT_NAME,
          'create-payment-request',
          [
            types.principal(institution.address),
            types.uint(1500),
            types.ascii('Semester tuition payment')
          ],
          student1.address
        )
      ]);

      expect(block.receipts[0].result).toEqual(types.ok(types.uint(1))); // request ID
    });

    it('should reject zero amount payment requests', () => {
      const block = chain.mineBlock([
        Tx.contractCall(
          CONTRACT_NAME,
          'create-payment-request',
          [
            types.principal(institution.address),
            types.uint(0),
            types.ascii('Invalid payment request')
          ],
          student1.address
        )
      ]);

      expect(block.receipts[0].result).toEqual(types.err(types.uint(104))); // err-invalid-amount
    });
  });

  describe('Read-Only Functions', () => {
    beforeEach(() => {
      // Register student and set up some data
      chain.mineBlock([
        Tx.contractCall(
          CONTRACT_NAME,
          'register-student',
          [
            types.ascii('Eva Davis'),
            types.ascii('eva.davis@university.edu')
          ],
          student1.address
        )
      ]);

      chain.mineBlock([
        Tx.contractCall(
          CONTRACT_NAME,
          'deposit-funds',
          [types.uint(1000)],
          student1.address
        )
      ]);
    });

    it('should retrieve student profile correctly', () => {
      const result = chain.callReadOnlyFn(
        CONTRACT_NAME,
        'get-student-profile',
        [types.uint(1)],
        deployer.address
      );

      expect(result.result).toContain('wallet-address');
      expect(result.result).toContain('name');
      expect(result.result).toContain('balance');
    });

    it('should get student ID from wallet address', () => {
      const result = chain.callReadOnlyFn(
        CONTRACT_NAME,
        'get-student-id',
        [types.principal(student1.address)],
        deployer.address
      );

      expect(result.result).toEqual(types.ok(types.uint(1)));
    });

    it('should return error for non-existent student profile', () => {
      const result = chain.callReadOnlyFn(
        CONTRACT_NAME,
        'get-student-profile',
        [types.uint(999)],
        deployer.address
      );

      expect(result.result).toEqual(types.none());
    });

    it('should calculate financial health score', () => {
      // Set up some financial activity first
      chain.mineBlock([
        Tx.contractCall(
          CONTRACT_NAME,
          'set-monthly-budget',
          [types.uint(500)],
          student1.address
        )
      ]);

      chain.mineBlock([
        Tx.contractCall(
          CONTRACT_NAME,
          'complete-literacy-module',
          [
            types.ascii('financial-planning'),
            types.uint(90)
          ],
          student1.address
        )
      ]);

      const result = chain.callReadOnlyFn(
        CONTRACT_NAME,
        'get-financial-health-score',
        [types.uint(1)],
        deployer.address
      );

      expect(result.result).toContain('ok');
    });
  });
});