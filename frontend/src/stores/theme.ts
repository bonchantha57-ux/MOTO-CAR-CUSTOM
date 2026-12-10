import { defineStore } from 'pinia'
import { ref, computed } from 'vue'

export type ThemeMode = 'dark'

export const useThemeStore = defineStore('theme', () => {
  // Always use the single unified clean dark theme; clear any legacy light-mode preference
  if (typeof window !== 'undefined') {
    try {
      localStorage.removeItem('mcc_theme')
      localStorage.removeItem('mcc_theme_mode_v2')
      localStorage.removeItem('mcc_theme_mode_v3')
    } catch (e) {}
  }

  const currentTheme = ref<ThemeMode>('dark')
  const isLight = computed(() => false)
  const isDark = computed(() => true)

  const applyThemeToDOM = () => {
    if (typeof document === 'undefined') return
    const root = document.documentElement
    const body = document.body

    root.setAttribute('data-theme', 'dark')
    root.classList.add('theme-dark')
    root.classList.remove('theme-light')
    body.classList.add('theme-dark')
    body.classList.remove('theme-light')
  }

  applyThemeToDOM()

  const setTheme = () => applyThemeToDOM()
  const toggleTheme = () => applyThemeToDOM()

  return {
    currentTheme,
    isLight,
    isDark,
    setTheme,
    toggleTheme
  }
})
