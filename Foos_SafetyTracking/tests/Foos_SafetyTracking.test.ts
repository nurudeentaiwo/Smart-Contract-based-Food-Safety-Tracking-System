import { describe, it, expect, beforeEach } from 'vitest';

// Mock Clarity contract functions
const mockContract = {
  participants: new Map(),
  batches: new Map(),
  products: new Map(),
  checkpoints: new Map(),
  temperatureLogs: new Map(),
  inspections: new Map(),
  recalls: new Map(),
  counters: {
    product: 0,
    batch: 0,
    inspection: 0,
    recall: 0
  }
};

// Helper functions simulating contract behavior
function registerParticipant(address: string, name: string, role: string, isVerified = false) {
  mockContract.participants.set(address, { name, role, isVerified });
  return { ok: true };
}

function verifyParticipant(address: string) {
  const participant = mockContract.participants.get(address);
  if (!participant) return { err: 401 };
  participant.isVerified = true;
  return { ok: true };
}

function createBatch(producer: string, batchNumber: string, isOrganic: boolean) {
  const participant = mockContract.participants.get(producer);
  if (!participant?.isVerified) return { err: 409 };
  
  const batchId = ++mockContract.counters.batch;
  mockContract.batches.set(batchId, { producer, batchNumber, isOrganic });
  return { ok: batchId };
}

function registerProduct(producer: string, name: string, category: number, batchId: number, expiryDate: number) {
  const participant = mockContract.participants.get(producer);
  if (!participant?.isVerified) return { err: 409 };
  if (!mockContract.batches.has(batchId)) return { err: 401 };
  
  const productId = ++mockContract.counters.product;
  mockContract.products.set(productId, {
    name,
    category,
    producer,
    batchId,
    expiryDate,
    isRecalled: false,
    qualityScore: 100,
    currentHandler: producer
  });
  return { ok: productId };
}

function logTemperature(productId: number, temperature: number, category: number) {
  const product = mockContract.products.get(productId);
  if (!product) return { err: 401 };
  
  const isSafe = isTemperatureSafe(temperature, category);
  if (!isSafe) {
    product.qualityScore = Math.max(0, product.qualityScore - 10);
  }
  return { ok: true, isSafe };
}

function isTemperatureSafe(temp: number, category: number): boolean {
  const ranges = {
    1: [0, 100],    // Produce
    2: [-20, 40],   // Meat
    3: [0, 70],     // Dairy
    4: [-20, 20]    // Seafood
  };
  const [min, max] = ranges[category] || [0, 250];
  return temp >= min && temp <= max;
}

function conductInspection(productId: number, passed: boolean, score: number) {
  const product = mockContract.products.get(productId);
  if (!product) return { err: 401 };
  
  product.qualityScore = score;
  const inspectionId = ++mockContract.counters.inspection;
  mockContract.inspections.set(inspectionId, { productId, passed, score });
  return { ok: inspectionId };
}

function initiateRecall(batchId: number, severity: number) {
  if (!mockContract.batches.has(batchId)) return { err: 401 };
  
  const recallId = ++mockContract.counters.recall;
  mockContract.recalls.set(recallId, { batchId, severity, isActive: true });
  return { ok: recallId };
}

function isProductSafe(productId: number, currentTime: number) {
  const product = mockContract.products.get(productId);
  if (!product) return { err: 401 };
  
  const isSafe = !product.isRecalled && 
                 currentTime <= product.expiryDate && 
                 product.qualityScore >= 70;
  return { ok: isSafe };
}

describe('Food Safety Tracking System', () => {
  beforeEach(() => {
    mockContract.participants.clear();
    mockContract.batches.clear();
    mockContract.products.clear();
    mockContract.checkpoints.clear();
    mockContract.temperatureLogs.clear();
    mockContract.inspections.clear();
    mockContract.recalls.clear();
    mockContract.counters = { product: 0, batch: 0, inspection: 0, recall: 0 };
  });

  describe('Participant Management', () => {
    it('should register a new participant', () => {
      const result = registerParticipant('SP001', 'Farm Co', 'Producer');
      expect(result.ok).toBe(true);
      expect(mockContract.participants.get('SP001')).toBeDefined();
    });

    it('should verify a participant', () => {
      registerParticipant('SP001', 'Farm Co', 'Producer');
      const result = verifyParticipant('SP001');
      expect(result.ok).toBe(true);
      expect(mockContract.participants.get('SP001')?.isVerified).toBe(true);
    });
  });

  describe('Batch Management', () => {
    it('should create a batch for verified participant', () => {
      registerParticipant('SP001', 'Farm Co', 'Producer', true);
      const result = createBatch('SP001', 'BATCH-2024-001', true);
      expect(result.ok).toBe(1);
      expect(mockContract.batches.get(1)).toBeDefined();
    });

    it('should reject batch creation for unverified participant', () => {
      registerParticipant('SP001', 'Farm Co', 'Producer', false);
      const result = createBatch('SP001', 'BATCH-2024-001', true);
      expect(result.err).toBe(409);
    });
  });

  describe('Product Registration', () => {
    it('should register a product with valid batch', () => {
      registerParticipant('SP001', 'Farm Co', 'Producer', true);
      createBatch('SP001', 'BATCH-001', true);
      const result = registerProduct('SP001', 'Organic Apples', 1, 1, 1000000);
      expect(result.ok).toBe(1);
      expect(mockContract.products.get(1)?.qualityScore).toBe(100);
    });

    it('should initialize product with quality score of 100', () => {
      registerParticipant('SP001', 'Farm Co', 'Producer', true);
      createBatch('SP001', 'BATCH-001', true);
      registerProduct('SP001', 'Organic Apples', 1, 1, 1000000);
      expect(mockContract.products.get(1)?.qualityScore).toBe(100);
    });
  });

  describe('Temperature Monitoring', () => {
    it('should accept safe temperature for produce', () => {
      registerParticipant('SP001', 'Farm Co', 'Producer', true);
      createBatch('SP001', 'BATCH-001', true);
      registerProduct('SP001', 'Apples', 1, 1, 1000000);
      const result = logTemperature(1, 50, 1); // 5°C for produce
      expect(result.isSafe).toBe(true);
      expect(mockContract.products.get(1)?.qualityScore).toBe(100);
    });

    it('should reduce quality score for unsafe temperature', () => {
      registerParticipant('SP001', 'Farm Co', 'Producer', true);
      createBatch('SP001', 'BATCH-001', true);
      registerProduct('SP001', 'Apples', 1, 1, 1000000);
      logTemperature(1, 150, 1); // 15°C - too high for produce
      expect(mockContract.products.get(1)?.qualityScore).toBe(90);
    });

    it('should validate temperature ranges by category', () => {
      expect(isTemperatureSafe(50, 1)).toBe(true);   // Produce
      expect(isTemperatureSafe(0, 2)).toBe(true);    // Meat
      expect(isTemperatureSafe(-25, 2)).toBe(false); // Meat too cold
      expect(isTemperatureSafe(35, 3)).toBe(true);   // Dairy
    });
  });

  describe('Quality Inspections', () => {
    it('should conduct inspection and update quality score', () => {
      registerParticipant('SP001', 'Farm Co', 'Producer', true);
      createBatch('SP001', 'BATCH-001', true);
      registerProduct('SP001', 'Apples', 1, 1, 1000000);
      const result = conductInspection(1, true, 85);
      expect(result.ok).toBe(1);
      expect(mockContract.products.get(1)?.qualityScore).toBe(85);
    });

    it('should record failed inspection', () => {
      registerParticipant('SP001', 'Farm Co', 'Producer', true);
      createBatch('SP001', 'BATCH-001', true);
      registerProduct('SP001', 'Apples', 1, 1, 1000000);
      conductInspection(1, false, 60);
      expect(mockContract.inspections.get(1)?.passed).toBe(false);
    });
  });

  describe('Product Recall', () => {
    it('should initiate recall for a batch', () => {
      registerParticipant('SP001', 'Farm Co', 'Producer', true);
      createBatch('SP001', 'BATCH-001', true);
      const result = initiateRecall(1, 3);
      expect(result.ok).toBe(1);
      expect(mockContract.recalls.get(1)?.isActive).toBe(true);
    });

    it('should reject recall for non-existent batch', () => {
      const result = initiateRecall(999, 3);
      expect(result.err).toBe(401);
    });
  });

  describe('Product Safety Checks', () => {
    it('should pass safety check for good product', () => {
      registerParticipant('SP001', 'Farm Co', 'Producer', true);
      createBatch('SP001', 'BATCH-001', true);
      registerProduct('SP001', 'Apples', 1, 1, 1000000);
      const result = isProductSafe(1, 500000);
      expect(result.ok).toBe(true);
    });

    it('should fail safety check for expired product', () => {
      registerParticipant('SP001', 'Farm Co', 'Producer', true);
      createBatch('SP001', 'BATCH-001', true);
      registerProduct('SP001', 'Apples', 1, 1, 1000000);
      const result = isProductSafe(1, 1500000);
      expect(result.ok).toBe(false);
    });

    it('should fail safety check for low quality score', () => {
      registerParticipant('SP001', 'Farm Co', 'Producer', true);
      createBatch('SP001', 'BATCH-001', true);
      registerProduct('SP001', 'Apples', 1, 1, 1000000);
      conductInspection(1, false, 50);
      const result = isProductSafe(1, 500000);
      expect(result.ok).toBe(false);
    });
  });
});