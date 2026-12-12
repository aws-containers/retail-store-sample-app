package com.amazon.sample.carts.services;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertTrue;

import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;

public class InMemoryCartServiceTests extends AbstractServiceTests {

  private InMemoryCartService service;

  @BeforeEach
  void setUp() {
    this.service = new InMemoryCartService();
  }

  @Override
  public CartService getService() {
    return this.service;
  }

  @Test
  void testItemLookupAndUpdateAndExists() {
    assertFalse(this.service.exists("cust-1"));
    assertTrue(this.service.item("cust-1", "missing").isEmpty());

    this.service.add("cust-1", "item-a", 2, 150);
    assertTrue(this.service.exists("cust-1"));
    assertEquals(1, this.service.items("cust-1").size());

    var found = this.service.item("cust-1", "item-a");
    assertTrue(found.isPresent());
    assertEquals(2, found.get().getQuantity());
    assertEquals(150, found.get().getUnitPrice());

    this.service.update("cust-1", "item-a", 5, 200);
    var updated = this.service.item("cust-1", "item-a");
    assertTrue(updated.isPresent());
    assertEquals(5, updated.get().getQuantity());
    assertEquals(200, updated.get().getUnitPrice());
  }

  @Test
  void testMergeReturnsNullWithoutAwsDependencies() {
    assertNull(this.service.merge("session-1", "cust-1"));
  }
}
