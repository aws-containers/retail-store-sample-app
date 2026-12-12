package com.amazon.sample.ui.web;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.ArgumentMatchers.anyInt;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.BDDMockito.given;

import com.amazon.sample.ui.config.ThymeleafConfig;
import com.amazon.sample.ui.services.carts.CartsService;
import com.amazon.sample.ui.services.carts.model.Cart;
import com.amazon.sample.ui.services.catalog.CatalogService;
import com.amazon.sample.ui.services.catalog.model.Product;
import com.amazon.sample.ui.services.catalog.model.ProductPage;
import com.amazon.sample.ui.services.catalog.model.ProductTag;
import com.amazon.sample.ui.services.recommendations.RecommendationsService;
import com.amazon.sample.ui.web.util.CommonAttributesControllerAdvice;
import com.amazon.sample.ui.web.util.SessionIDWebFilter;
import com.amazon.sample.ui.web.util.ThemeAttributeControllerAdvice;
import java.util.Collections;
import java.util.List;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.reactive.WebFluxTest;
import org.springframework.context.annotation.Import;
import org.springframework.http.MediaType;
import org.springframework.test.context.TestPropertySource;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.web.reactive.server.WebTestClient;
import reactor.core.publisher.Flux;
import reactor.core.publisher.Mono;

@WebFluxTest(controllers = { HomeController.class, CatalogController.class })
@Import({
  ThymeleafConfig.class,
  CommonAttributesControllerAdvice.class,
  ThemeAttributeControllerAdvice.class,
  SessionIDWebFilter.class,
})
@TestPropertySource(
  properties = {
    "retail.ui.theme=default",
    "retail.ui.disable-demo-warnings=false",
    "retail.ui.search.enabled=false",
  }
)
class HomeAndCatalogControllerTest {

  @Autowired
  private WebTestClient webTestClient;

  @MockitoBean
  private CatalogService catalogService;

  @MockitoBean
  private CartsService cartsService;

  @MockitoBean
  private RecommendationsService recommendationsService;

  @BeforeEach
  void setUp() {
    ProductTag tag = new ProductTag("smart", "Smart");
    Product product = new Product(
      "prod-1",
      "Temporal Tickstopper",
      "Precision spy watch",
      250,
      List.of(tag)
    );
    ProductPage page = new ProductPage(1, 6, 1, List.of(product));

    given(
      this.catalogService.getProducts(
          anyString(),
          anyString(),
          anyInt(),
          anyInt()
        )
    ).willReturn(Mono.just(page));
    given(this.catalogService.getTags()).willReturn(Flux.just(tag));
    given(this.catalogService.getProduct("prod-1")).willReturn(
      Mono.just(product)
    );
    given(this.recommendationsService.getRecommendations(anyString(), anyInt()))
      .willReturn(Flux.just(product));
    given(this.cartsService.getCart(anyString())).willReturn(
      Mono.just(new Cart(Collections.emptyList()))
    );
  }

  @Test
  void homePage_withTextHtmlAccept_returnsOkAndRenderedHtml() {
    this.webTestClient.get()
      .uri("/")
      .accept(MediaType.TEXT_HTML)
      .exchange()
      .expectStatus()
      .isOk()
      .expectHeader()
      .contentTypeCompatibleWith(MediaType.TEXT_HTML)
      .expectBody(String.class)
      .value(body -> assertThat(body).contains("Temporal Tickstopper"));
  }

  @Test
  void catalogPage_withTextHtmlAccept_returnsOkAndRenderedProducts() {
    this.webTestClient.get()
      .uri("/catalog")
      .accept(MediaType.TEXT_HTML)
      .exchange()
      .expectStatus()
      .isOk()
      .expectHeader()
      .contentTypeCompatibleWith(MediaType.TEXT_HTML)
      .expectBody(String.class)
      .value(body -> {
        assertThat(body).contains("Temporal Tickstopper");
        assertThat(body).contains("Smart");
      });
  }

  @Test
  void catalogProductDetail_withTextHtmlAccept_returnsOk() {
    this.webTestClient.get()
      .uri("/catalog/prod-1")
      .accept(MediaType.TEXT_HTML)
      .exchange()
      .expectStatus()
      .isOk()
      .expectHeader()
      .contentTypeCompatibleWith(MediaType.TEXT_HTML)
      .expectBody(String.class)
      .value(body -> assertThat(body).contains("Temporal Tickstopper"));
  }
}
