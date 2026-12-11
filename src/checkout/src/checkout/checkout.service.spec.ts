import { Test, TestingModule } from '@nestjs/testing';
import { CheckoutService } from './checkout.service';
import { ICheckoutRepository } from './repositories';
import { IOrdersService } from './orders/IOrdersService';
import { IShippingService } from './shipping';
import { CheckoutRequest } from './models/CheckoutRequest';
import { Checkout } from './models/Checkout';

describe('CheckoutService', () => {
  let service: CheckoutService;
  let checkoutRepository: jest.Mocked<ICheckoutRepository>;
  let ordersService: jest.Mocked<IOrdersService>;
  let shippingService: jest.Mocked<IShippingService>;

  beforeEach(async () => {
    checkoutRepository = {
      get: jest.fn(),
      set: jest.fn(),
      remove: jest.fn(),
    };
    ordersService = {
      create: jest.fn(),
    };
    shippingService = {
      getShippingRates: jest.fn(),
    };

    const module: TestingModule = await Test.createTestingModule({
      providers: [
        CheckoutService,
        { provide: 'CheckoutRepository', useValue: checkoutRepository },
        { provide: 'OrdersService', useValue: ordersService },
        { provide: 'ShippingService', useValue: shippingService },
      ],
    }).compile();

    service = module.get<CheckoutService>(CheckoutService);
  });

  it('returns null when checkout does not exist', async () => {
    checkoutRepository.get.mockResolvedValue(null);

    const result = await service.get('cust-missing');

    expect(result).toBeNull();
    expect(checkoutRepository.get).toHaveBeenCalledWith('cust-missing');
  });

  it('deserializes and returns an existing checkout', async () => {
    const stored: Checkout = {
      shippingRates: null,
      shippingAddress: {
        firstName: 'Ada',
        lastName: 'Lovelace',
        address1: '10 Downing St',
        address2: '',
        city: 'London',
        state: 'LN',
        zip: '10001',
        email: 'ada@example.com',
      },
      deliveryOptionToken: 'express',
      items: [
        {
          id: 'item-1',
          name: 'Gadget',
          quantity: 2,
          price: 150,
          totalCost: 300,
        },
      ],
      paymentId: 'pay-1',
      paymentToken: 'tok-1',
      subtotal: 300,
      shipping: 25,
      tax: 5,
      total: 330,
    };
    checkoutRepository.get.mockResolvedValue(JSON.stringify(stored));

    const result = await service.get('cust-1');

    expect(result).toBeInstanceOf(Checkout);
    expect(result.subtotal).toBe(300);
    expect(result.shipping).toBe(25);
    expect(result.total).toBe(330);
    expect(result.shippingAddress.email).toBe('ada@example.com');
  });

  it('calculates subtotal, tax, matching shipping rate, and persists checkout on update', async () => {
    const request: CheckoutRequest = {
      items: [
        { id: 'p1', name: 'Watch', quantity: 2, price: 100 },
        { id: 'p2', name: 'Pen', quantity: 1, price: 50 },
      ],
      shippingAddress: {
        firstName: 'Grace',
        lastName: 'Hopper',
        address1: '1 Main St',
        address2: '',
        city: 'Arlington',
        state: 'VA',
        zip: '22201',
        email: 'grace@example.com',
      },
      deliveryOptionToken: 'next-day',
    };

    shippingService.getShippingRates.mockResolvedValue({
      shipmentId: 'ship-1',
      rates: [
        {
          name: 'Standard',
          amount: 10,
          token: 'standard',
          estimatedDays: 5,
        },
        {
          name: 'Next Day',
          amount: 25,
          token: 'next-day',
          estimatedDays: 1,
        },
      ],
    });
    checkoutRepository.set.mockResolvedValue('OK');

    const result = await service.update('cust-2', request);

    expect(shippingService.getShippingRates).toHaveBeenCalledWith(request);
    expect(result.subtotal).toBe(250);
    expect(result.tax).toBe(5);
    expect(result.shipping).toBe(25);
    expect(result.total).toBe(280);
    expect(result.items[0].totalCost).toBe(200);
    expect(result.items[1].totalCost).toBe(50);
    expect(checkoutRepository.set).toHaveBeenCalledWith(
      'cust-2',
      expect.any(String),
    );
  });

  it('falls back to zero effective shipping and no tax when shippingAddress is omitted', async () => {
    const request: CheckoutRequest = {
      items: [{ id: 'p1', name: 'Watch', quantity: 1, price: 120 }],
      shippingAddress: null,
      deliveryOptionToken: null,
    };
    checkoutRepository.set.mockResolvedValue('OK');

    const result = await service.update('cust-3', request);

    expect(shippingService.getShippingRates).not.toHaveBeenCalled();
    expect(result.subtotal).toBe(120);
    expect(result.tax).toBe(-1);
    expect(result.shipping).toBe(-1);
    expect(result.total).toBe(120);
  });

  it('throws when submitting a non-existent checkout', async () => {
    checkoutRepository.get.mockResolvedValue(null);

    await expect(service.submit('cust-missing')).rejects.toThrow(
      'Checkout not found',
    );
    expect(ordersService.create).not.toHaveBeenCalled();
    expect(checkoutRepository.remove).not.toHaveBeenCalled();
  });

  it('submits order, deletes checkout state, and returns summary', async () => {
    const stored: Checkout = {
      shippingRates: null,
      shippingAddress: {
        firstName: 'Alan',
        lastName: 'Turing',
        address1: 'Bletchley Park',
        address2: '',
        city: 'Milton Keynes',
        state: 'MK',
        zip: '12345',
        email: 'alan@example.com',
      },
      deliveryOptionToken: 'standard',
      items: [
        {
          id: 'p1',
          name: 'Cipher',
          quantity: 1,
          price: 400,
          totalCost: 400,
        },
      ],
      paymentId: 'pay-9',
      paymentToken: 'tok-9',
      subtotal: 400,
      shipping: 10,
      tax: 5,
      total: 415,
    };
    checkoutRepository.get.mockResolvedValue(JSON.stringify(stored));
    ordersService.create.mockResolvedValue({
      id: 'order-777',
      items: [],
      shippingAddress: null,
    });
    checkoutRepository.remove.mockResolvedValue();

    const submitted = await service.submit('cust-4');

    expect(ordersService.create).toHaveBeenCalledTimes(1);
    expect(checkoutRepository.remove).toHaveBeenCalledWith('cust-4');
    expect(submitted).toEqual({
      orderId: 'order-777',
      email: 'alan@example.com',
      items: stored.items,
      subtotal: 400,
      shipping: 10,
      tax: 5,
      total: 415,
    });
  });
});
