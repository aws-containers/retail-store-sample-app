package repository

import (
	"context"
	"testing"

	"github.com/aws-containers/retail-store-sample-app/catalog/config"
	"github.com/stretchr/testify/assert"
	"github.com/stretchr/testify/require"
	"gorm.io/gorm"
)

func newInMemoryRepo(t *testing.T) CatalogRepository {
	t.Helper()

	repo, err := NewRepository(config.DatabaseConfiguration{
		Type: "in-memory",
	})
	require.NoError(t, err)
	require.NotNil(t, repo)

	return repo
}

func TestInMemoryRepository_GetProductsAndOrdering(t *testing.T) {
	repo := newInMemoryRepo(t)
	ctx := context.Background()

	products, err := repo.GetProducts([]string{}, "", 1, 10, ctx)
	require.NoError(t, err)
	assert.NotEmpty(t, products)

	ascProducts, err := repo.GetProducts([]string{}, "price_asc", 1, 10, ctx)
	require.NoError(t, err)
	require.GreaterOrEqual(t, len(ascProducts), 2)
	assert.LessOrEqual(t, ascProducts[0].Price, ascProducts[1].Price)

	descProducts, err := repo.GetProducts([]string{}, "price_desc", 1, 10, ctx)
	require.NoError(t, err)
	require.GreaterOrEqual(t, len(descProducts), 2)
	assert.GreaterOrEqual(t, descProducts[0].Price, descProducts[1].Price)

	pagedProducts, err := repo.GetProducts([]string{}, "", 1, 2, ctx)
	require.NoError(t, err)
	assert.Len(t, pagedProducts, 2)
}

func TestInMemoryRepository_GetProductsEmptyResult(t *testing.T) {
	repo := newInMemoryRepo(t)
	ctx := context.Background()

	products, err := repo.GetProducts([]string{"non-existent-tag"}, "", 1, 10, ctx)
	require.NoError(t, err)
	assert.Empty(t, products)

	count, err := repo.CountProducts([]string{"non-existent-tag"}, ctx)
	require.NoError(t, err)
	assert.Equal(t, 0, count)
}

func TestInMemoryRepository_GetProductAndNotFound(t *testing.T) {
	repo := newInMemoryRepo(t)
	ctx := context.Background()

	product, err := repo.GetProduct("cc789f85-1476-452a-8100-9e74502198e0", ctx)
	require.NoError(t, err)
	require.NotNil(t, product)
	assert.Equal(t, "Temporal Tickstopper", product.Name)

	missing, err := repo.GetProduct("missing-product-id", ctx)
	assert.Nil(t, missing)
	assert.ErrorIs(t, err, gorm.ErrRecordNotFound)
}

func TestInMemoryRepository_CountAndTags(t *testing.T) {
	repo := newInMemoryRepo(t)
	ctx := context.Background()

	total, err := repo.CountProducts([]string{}, ctx)
	require.NoError(t, err)
	assert.Greater(t, total, 0)

	tags, err := repo.GetTags(ctx)
	require.NoError(t, err)
	assert.NotEmpty(t, tags)
}
