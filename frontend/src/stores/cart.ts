import { defineStore } from 'pinia'
import { ref, computed, watch } from 'vue'
import axios from 'axios'
import { useAuthStore } from './auth'
import { formatImageUrl, DEFAULT_PRODUCT_THUMB } from '@/utils/image'

export interface CartItem {
  id: number
  slug: string
  name: string
  sku: string
  thumbnail: string
  price: number // Current applied price (b2c or b2b)
  b2c_price: number
  b2b_price: number | null
  quantity: number
  category_name?: string
  brand_name?: string
  installation_selected?: boolean
  installation_fee?: number
}

export const useCartStore = defineStore('cart', () => {
  const authStore = useAuthStore()

  const getStorageKey = () => {
    return authStore.user?.id ? `motocar_cart_user_${authStore.user.id}` : 'motocar_cart_auth'
  }

  // Cart is ONLY available when user is authenticated with an account
  const loadItems = (): CartItem[] => {
    if (!authStore.isAuthenticated) {
      localStorage.removeItem('motocar_cart')
      return []
    }
    const savedCart = localStorage.getItem(getStorageKey())
    if (savedCart) {
      try {
        const parsed = JSON.parse(savedCart)
        if (Array.isArray(parsed)) {
          return parsed
            .filter(item => item.sku !== 'MCC-EXH-001' && item.name !== 'Akrapovič Evolution Titanium Full Exhaust System')
            .map(item => ({
              ...item,
              thumbnail: formatImageUrl(item.thumbnail, DEFAULT_PRODUCT_THUMB),
            }))
        }
      } catch {
        return []
      }
    }
    return []
  }

  const items = ref<CartItem[]>(loadItems())

  // If user logs in or out, synchronize cart state
  watch(() => authStore.isAuthenticated, (isAuth) => {
    if (!isAuth) {
      items.value = []
      localStorage.removeItem('motocar_cart')
    } else {
      items.value = loadItems()
    }
  })

  const persistCart = () => {
    if (authStore.isAuthenticated) {
      localStorage.setItem(getStorageKey(), JSON.stringify(items.value))
    } else {
      items.value = []
      localStorage.removeItem('motocar_cart')
    }
  }

  const totalItems = computed(() => {
    return items.value.reduce((sum, item) => sum + item.quantity, 0)
  })

  const subtotal = computed(() => {
    const raw = items.value.reduce((sum, item) => {
      const itemTotal = item.price * item.quantity
      const installTotal = (item.installation_selected && item.installation_fee) ? item.installation_fee : 0
      return sum + itemTotal + installTotal
    }, 0)
    return Math.round(raw * 100) / 100
  })

  const shippingFee = computed(() => {
    return 0
  })

  const totalAmount = computed(() => {
    return Math.round((subtotal.value + shippingFee.value) * 100) / 100
  })

  function addItem(product: any, quantity: number = 1, isB2B: boolean = false, withInstallation: boolean = false): boolean {
    if (!authStore.isAuthenticated) {
      items.value = []
      localStorage.removeItem('motocar_cart')
      return false
    }
    const existingIndex = items.value.findIndex(item => item.id === product.id)
    const appliedPrice = isB2B && product.b2b_price ? Number(product.b2b_price) : Number(product.b2c_price)

    const normalizedThumb = formatImageUrl(product.thumbnail || product.image, DEFAULT_PRODUCT_THUMB)

    if (existingIndex > -1) {
      items.value[existingIndex].quantity += quantity
      items.value[existingIndex].price = appliedPrice
      items.value[existingIndex].thumbnail = normalizedThumb
      if (withInstallation) {
        items.value[existingIndex].installation_selected = true
        items.value[existingIndex].installation_fee = 25
      }
    } else {
      items.value.push({
        id: product.id,
        slug: product.slug,
        name: product.name,
        sku: product.sku || `MCC-${product.id}`,
        thumbnail: normalizedThumb,
        price: appliedPrice,
        b2c_price: Number(product.b2c_price),
        b2b_price: product.b2b_price ? Number(product.b2b_price) : null,
        quantity: Math.max(1, quantity),
        category_name: product.category_name,
        brand_name: product.brand_name,
        installation_selected: withInstallation,
        installation_fee: withInstallation ? 25 : 0
      })
    }
    persistCart()
  }

  function updateQuantity(productId: number, newQty: number) {
    const item = items.value.find(i => i.id === productId)
    if (item) {
      if (newQty <= 0) {
        removeItem(productId)
      } else {
        item.quantity = newQty
        persistCart()
      }
    }
  }

  function removeItem(productId: number) {
    items.value = items.value.filter(i => i.id !== productId)
    persistCart()
  }

  function clearCart() {
    items.value = []
    persistCart()
  }

  function toggleInstallation(productId: number) {
    const item = items.value.find(i => i.id === productId)
    if (item) {
      item.installation_selected = !item.installation_selected
      item.installation_fee = item.installation_selected ? 25 : 0
      persistCart()
    }
  }

  async function syncWithCatalog() {
    if (!authStore.isAuthenticated || items.value.length === 0) return
    try {
      const res = await axios.get('/api/v1/products', { params: { per_page: 100, _t: Date.now() } })
      const catalog: any[] = res.data?.data || []
      if (catalog.length === 0) return

      let changed = false
      const isB2B = authStore.isB2B
      items.value = items.value.map((item) => {
        const match = catalog.find((p) => Number(p.id) === Number(item.id) || (item.sku && p.sku === item.sku))
        const nextThumb = match
          ? formatImageUrl(match.thumbnail, DEFAULT_PRODUCT_THUMB)
          : formatImageUrl(item.thumbnail, DEFAULT_PRODUCT_THUMB)
        if (!match) {
          if (nextThumb !== item.thumbnail) {
            changed = true
            return { ...item, thumbnail: nextThumb }
          }
          return item
        }
        const nextB2c = Number(match.b2c_price)
        const nextB2b = match.b2b_price ? Number(match.b2b_price) : null
        const nextPrice = isB2B && nextB2b ? nextB2b : nextB2c
        if (
          nextThumb !== item.thumbnail ||
          match.name !== item.name ||
          match.slug !== item.slug ||
          nextPrice !== item.price
        ) {
          changed = true
          return {
            ...item,
            name: match.name,
            slug: match.slug,
            thumbnail: nextThumb,
            price: nextPrice,
            b2c_price: nextB2c,
            b2b_price: nextB2b,
          }
        }
        return item
      })
      if (changed) {
        persistCart()
      }
    } catch {}
  }

  return {
    items,
    totalItems,
    subtotal,
    shippingFee,
    totalAmount,
    addItem,
    updateQuantity,
    removeItem,
    clearCart,
    toggleInstallation,
    syncWithCatalog,
  }
})
