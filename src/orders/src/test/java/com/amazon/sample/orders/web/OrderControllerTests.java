package com.amazon.sample.orders.web;

import static org.hamcrest.Matchers.hasSize;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.BDDMockito.given;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.verifyNoInteractions;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.content;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import com.amazon.sample.orders.chaos.ChaosFilter;
import com.amazon.sample.orders.entities.OrderEntity;
import com.amazon.sample.orders.entities.OrderItemEntity;
import com.amazon.sample.orders.entities.ShippingAddressEntity;
import com.amazon.sample.orders.services.OrderService;
import com.amazon.sample.orders.web.payload.OrderItemMapperImpl;
import com.amazon.sample.orders.web.payload.OrderMapperImpl;
import com.amazon.sample.orders.web.payload.ShippingAddressMapperImpl;
import java.time.LocalDateTime;
import java.util.List;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.WebMvcTest;
import org.springframework.context.annotation.ComponentScan;
import org.springframework.context.annotation.FilterType;
import org.springframework.context.annotation.Import;
import org.springframework.http.MediaType;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.web.servlet.MockMvc;

@WebMvcTest(
  value = OrderController.class,
  excludeFilters = @ComponentScan.Filter(
    type = FilterType.ASSIGNABLE_TYPE,
    classes = ChaosFilter.class
  )
)
@Import({
  OrderMapperImpl.class,
  OrderItemMapperImpl.class,
  ShippingAddressMapperImpl.class,
})
class OrderControllerTests {

  @Autowired
  private MockMvc mockMvc;

  @MockitoBean
  private OrderService orderService;

  private OrderEntity sampleOrderEntity() {
    OrderEntity entity = new OrderEntity(
      List.of(new OrderItemEntity("prod-1", 2, 100, 200)),
      new ShippingAddressEntity(
        "Ada",
        "Lovelace",
        "ada@example.com",
        "10 Main St",
        "",
        "London",
        "10001",
        "UK"
      )
    );
    entity.setId("order-123");
    entity.setCreatedDate(LocalDateTime.of(2026, 12, 11, 9, 0));
    return entity;
  }

  @Test
  void createOrder_withValidPayload_returnsMappedExistingOrder()
    throws Exception {
    given(this.orderService.create(any(OrderEntity.class))).willReturn(
      sampleOrderEntity()
    );

    String payload = """
      {
        "shippingAddress": {
          "firstName": "Ada",
          "lastName": "Lovelace",
          "email": "ada@example.com",
          "address1": "10 Main St",
          "address2": "",
          "city": "London",
          "zipCode": "10001",
          "state": "UK"
        },
        "items": [
          {
            "productId": "prod-1",
            "quantity": 2,
            "unitCost": 100,
            "totalCost": 200
          }
        ]
      }
      """;

    mockMvc
      .perform(
        post("/orders")
          .contentType(MediaType.APPLICATION_JSON)
          .accept(MediaType.APPLICATION_JSON)
          .content(payload)
      )
      .andExpect(status().isOk())
      .andExpect(content().contentType(MediaType.APPLICATION_JSON))
      .andExpect(jsonPath("$.id").value("order-123"))
      .andExpect(jsonPath("$.shippingAddress.email").value("ada@example.com"))
      .andExpect(jsonPath("$.items", hasSize(1)))
      .andExpect(jsonPath("$.items[0].productId").value("prod-1"))
      .andExpect(jsonPath("$.items[0].quantity").value(2));

    verify(this.orderService).create(any(OrderEntity.class));
  }

  @Test
  void listOrders_returnsMappedOrders() throws Exception {
    given(this.orderService.list()).willReturn(List.of(sampleOrderEntity()));

    mockMvc
      .perform(get("/orders").accept(MediaType.APPLICATION_JSON))
      .andExpect(status().isOk())
      .andExpect(content().contentType(MediaType.APPLICATION_JSON))
      .andExpect(jsonPath("$", hasSize(1)))
      .andExpect(jsonPath("$[0].id").value("order-123"));
  }

  @Test
  void createOrder_withMalformedJson_returnsBadRequest() throws Exception {
    mockMvc
      .perform(
        post("/orders")
          .contentType(MediaType.APPLICATION_JSON)
          .accept(MediaType.APPLICATION_JSON)
          .content("{invalid-json")
      )
      .andExpect(status().isBadRequest());

    verifyNoInteractions(this.orderService);
  }

  @Test
  void createOrder_withMissingBody_returnsBadRequest() throws Exception {
    mockMvc
      .perform(
        post("/orders")
          .contentType(MediaType.APPLICATION_JSON)
          .accept(MediaType.APPLICATION_JSON)
      )
      .andExpect(status().isBadRequest());

    verifyNoInteractions(this.orderService);
  }

  @Test
  void createOrder_withWrongContentType_returnsUnsupportedMediaType()
    throws Exception {
    mockMvc
      .perform(
        post("/orders")
          .contentType(MediaType.TEXT_PLAIN)
          .accept(MediaType.APPLICATION_JSON)
          .content("plain text")
      )
      .andExpect(status().isUnsupportedMediaType());

    verifyNoInteractions(this.orderService);
  }
}
