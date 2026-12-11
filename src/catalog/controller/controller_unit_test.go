package controller

import (
	"encoding/json"
	"net/http"
	"net/http/httptest"
	"testing"

	"github.com/aws-containers/retail-store-sample-app/catalog/api"
	"github.com/aws-containers/retail-store-sample-app/catalog/config"
	"github.com/aws-containers/retail-store-sample-app/catalog/model"
	"github.com/aws-containers/retail-store-sample-app/catalog/repository"
	"github.com/gin-gonic/gin"
	"github.com/stretchr/testify/assert"
	"github.com/stretchr/testify/require"
)

func setupUnitRouter(t *testing.T) *gin.Engine {
	t.Helper()
	gin.SetMode(gin.TestMode)

	repo, err := repository.NewRepository(config.DatabaseConfiguration{
		Type: "in-memory",
	})
	require.NoError(t, err)

	catalogAPI, err := api.NewCatalogAPI(repo, nil)
	require.NoError(t, err)

	ctrl, err := NewController(catalogAPI)
	require.NoError(t, err)

	router := gin.New()
	group := router.Group("/catalog")
	group.GET("/products", ctrl.GetProducts)
	group.GET("/products/:id", ctrl.GetProduct)
	group.GET("/size", ctrl.CatalogSize)
	group.GET("/tags", ctrl.ListTags)
	group.GET("/search", ctrl.SearchProducts)

	return router
}

func TestController_GetProductsSuccessAndEmpty(t *testing.T) {
	router := setupUnitRouter(t)

	w := httptest.NewRecorder()
	req := httptest.NewRequest(http.MethodGet, "/catalog/products", nil)
	router.ServeHTTP(w, req)

	assert.Equal(t, http.StatusOK, w.Code)

	var products []model.Product
	require.NoError(t, json.Unmarshal(w.Body.Bytes(), &products))
	assert.NotEmpty(t, products)

	emptyW := httptest.NewRecorder()
	emptyReq := httptest.NewRequest(http.MethodGet, "/catalog/products?tags=non-existent-tag", nil)
	router.ServeHTTP(emptyW, emptyReq)

	assert.Equal(t, http.StatusOK, emptyW.Code)

	var emptyProducts []model.Product
	require.NoError(t, json.Unmarshal(emptyW.Body.Bytes(), &emptyProducts))
	assert.Empty(t, emptyProducts)
}

func TestController_GetProductSuccessAndNotFound(t *testing.T) {
	router := setupUnitRouter(t)

	w := httptest.NewRecorder()
	req := httptest.NewRequest(http.MethodGet, "/catalog/products/cc789f85-1476-452a-8100-9e74502198e0", nil)
	router.ServeHTTP(w, req)

	assert.Equal(t, http.StatusOK, w.Code)

	var product model.Product
	require.NoError(t, json.Unmarshal(w.Body.Bytes(), &product))
	assert.Equal(t, "Temporal Tickstopper", product.Name)

	missingW := httptest.NewRecorder()
	missingReq := httptest.NewRequest(http.MethodGet, "/catalog/products/missing-id", nil)
	router.ServeHTTP(missingW, missingReq)

	assert.Equal(t, http.StatusNotFound, missingW.Code)
}

func TestController_SizeAndTagsAndValidation(t *testing.T) {
	router := setupUnitRouter(t)

	sizeW := httptest.NewRecorder()
	router.ServeHTTP(sizeW, httptest.NewRequest(http.MethodGet, "/catalog/size", nil))
	assert.Equal(t, http.StatusOK, sizeW.Code)

	var sizeResp model.CatalogSizeResponse
	require.NoError(t, json.Unmarshal(sizeW.Body.Bytes(), &sizeResp))
	assert.Greater(t, sizeResp.Size, 0)

	emptySizeW := httptest.NewRecorder()
	router.ServeHTTP(emptySizeW, httptest.NewRequest(http.MethodGet, "/catalog/size?tags=non-existent-tag", nil))
	assert.Equal(t, http.StatusOK, emptySizeW.Code)

	var emptySizeResp model.CatalogSizeResponse
	require.NoError(t, json.Unmarshal(emptySizeW.Body.Bytes(), &emptySizeResp))
	assert.Equal(t, 0, emptySizeResp.Size)

	tagsW := httptest.NewRecorder()
	router.ServeHTTP(tagsW, httptest.NewRequest(http.MethodGet, "/catalog/tags", nil))
	assert.Equal(t, http.StatusOK, tagsW.Code)

	var tags []model.Tag
	require.NoError(t, json.Unmarshal(tagsW.Body.Bytes(), &tags))
	assert.NotEmpty(t, tags)

	badW := httptest.NewRecorder()
	router.ServeHTTP(badW, httptest.NewRequest(http.MethodGet, "/catalog/products?page=invalid", nil))
	assert.Equal(t, http.StatusBadRequest, badW.Code)
}
