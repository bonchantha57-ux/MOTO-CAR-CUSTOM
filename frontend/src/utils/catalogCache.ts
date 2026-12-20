/**
 * Clear stale catalog and dashboard caches across Admin and Storefront views after mutations.
 */
export function clearCatalogSessionCaches(): void {
  try {
    const exactKeys = [
      'admin_cached_products',
      'admin_cached_stats',
      'cached_home_featured',
      'cached_categories',
      'cached_brands',
    ]
    exactKeys.forEach((k) => sessionStorage.removeItem(k))

    for (let i = sessionStorage.length - 1; i >= 0; i--) {
      const key = sessionStorage.key(i)
      if (key && (key.startsWith('mcc_products_') || key.startsWith('mcc_detail_'))) {
        sessionStorage.removeItem(key)
      }
    }
  } catch (e) {}
}
