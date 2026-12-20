<script setup lang="ts">
import { computed, onMounted, onUnmounted } from 'vue'
import { AlertTriangle, Trash2, X } from 'lucide-vue-next'
import { useLanguageStore } from '@/stores/language'
import { handleProductImageError } from '@/utils/image'

interface Props {
  open: boolean
  title?: string
  message?: string
  itemName?: string
  itemMeta?: string
  imageUrl?: string
  confirmText?: string
  cancelText?: string
  loading?: boolean
}

const props = withDefaults(defineProps<Props>(), {
  open: false,
  title: '',
  message: '',
  itemName: '',
  itemMeta: '',
  imageUrl: '',
  confirmText: '',
  cancelText: '',
  loading: false,
})

const emit = defineEmits<{
  (e: 'confirm'): void
  (e: 'cancel'): void
}>()

const langStore = useLanguageStore()

const labels = computed(() => {
  const lang = langStore.currentLang
  if (lang === 'km') {
    return {
      title: 'បញ្ជាក់ការលុបទិន្នន័យ',
      message: 'តើអ្នកប្រាកដជាចង់លុបទិន្នន័យនេះចេញពីប្រព័ន្ធជាអចិន្ត្រៃយ៍មែនទេ? សកម្មភាពនេះមិនអាចត្រឡប់វិញបានទេ។',
      confirm: 'លុបចោលឥឡូវនេះ',
      deleting: 'កំពុងលុប...',
      cancel: 'បោះបង់',
    }
  }
  if (lang === 'zh') {
    return {
      title: '确认永久删除',
      message: '确定要从数据库中永久删除此项吗？此操作无法撤销。',
      confirm: '确认删除',
      deleting: '正在删除...',
      cancel: '取消',
    }
  }
  return {
    title: 'Confirm Deletion',
    message: 'Are you sure you want to permanently remove this item from the database? This action cannot be undone.',
    confirm: 'Delete Permanently',
    deleting: 'Deleting...',
    cancel: 'Cancel',
  }
})

const handleClose = () => {
  if (!props.loading) {
    emit('cancel')
  }
}

const onKeyDown = (e: KeyboardEvent) => {
  if (props.open && e.key === 'Escape') {
    handleClose()
  }
}

onMounted(() => {
  window.addEventListener('keydown', onKeyDown)
})

onUnmounted(() => {
  window.removeEventListener('keydown', onKeyDown)
})
</script>

<template>
  <Teleport to="body">
    <Transition name="delete-modal-fade">
      <div
        v-if="open"
        class="del-modal-backdrop"
        role="dialog"
        aria-modal="true"
        @click.self="handleClose"
      >
        <div class="del-modal-card">
          <div class="del-modal-accent-bar"></div>

          <button
            type="button"
            class="del-close-btn"
            :disabled="loading"
            aria-label="Close"
            @click="handleClose"
          >
            <X :size="18" />
          </button>

          <div class="del-icon-wrap">
            <div class="del-icon-halo"></div>
            <div class="del-icon-circle">
              <AlertTriangle :size="26" />
            </div>
          </div>

          <h3 class="del-title">{{ title || labels.title }}</h3>
          <p class="del-message">{{ message || labels.message }}</p>

          <div v-if="itemName" class="del-target-card">
            <img
              v-if="imageUrl"
              :src="imageUrl"
              :alt="itemName"
              class="del-target-thumb"
              @error="handleProductImageError($event)"
            />
            <div class="del-target-info">
              <strong class="del-target-name">{{ itemName }}</strong>
              <span v-if="itemMeta" class="del-target-meta">{{ itemMeta }}</span>
            </div>
          </div>

          <div class="del-actions">
            <button
              type="button"
              class="del-btn-cancel"
              :disabled="loading"
              @click="handleClose"
            >
              {{ cancelText || labels.cancel }}
            </button>
            <button
              type="button"
              class="del-btn-confirm"
              :disabled="loading"
              @click="emit('confirm')"
            >
              <span v-if="loading" class="del-spinner"></span>
              <Trash2 v-else :size="16" />
              <span>{{ loading ? labels.deleting : (confirmText || labels.confirm) }}</span>
            </button>
          </div>
        </div>
      </div>
    </Transition>
  </Teleport>
</template>

<style scoped>
.del-modal-backdrop {
  position: fixed;
  inset: 0;
  z-index: 99999;
  display: flex;
  align-items: center;
  justify-content: center;
  padding: 1.25rem;
  background: rgba(2, 6, 23, 0.78);
  backdrop-filter: blur(8px);
}

.del-modal-card {
  position: relative;
  width: 100%;
  max-width: 440px;
  background: linear-gradient(165deg, #111827 0%, #0b1120 100%);
  border: 1px solid rgba(239, 68, 68, 0.28);
  border-radius: 18px;
  padding: 2rem 1.75rem 1.6rem;
  box-shadow:
    0 24px 60px rgba(0, 0, 0, 0.65),
    0 0 0 1px rgba(255, 255, 255, 0.05) inset;
  overflow: hidden;
  text-align: center;
}

.del-modal-accent-bar {
  position: absolute;
  top: 0;
  left: 0;
  right: 0;
  height: 3px;
  background: linear-gradient(90deg, #ef4444, #f97316, #ef4444);
}

.del-close-btn {
  position: absolute;
  top: 14px;
  right: 14px;
  width: 32px;
  height: 32px;
  border-radius: 8px;
  border: 1px solid rgba(255, 255, 255, 0.08);
  background: rgba(255, 255, 255, 0.04);
  color: #94a3b8;
  display: flex;
  align-items: center;
  justify-content: center;
  cursor: pointer;
  transition: all 0.2s;
}

.del-close-btn:hover:not(:disabled) {
  background: rgba(255, 255, 255, 0.1);
  color: #ffffff;
}

.del-icon-wrap {
  position: relative;
  width: 64px;
  height: 64px;
  margin: 0 auto 1.15rem;
  display: flex;
  align-items: center;
  justify-content: center;
}

.del-icon-halo {
  position: absolute;
  inset: 0;
  border-radius: 50%;
  background: rgba(239, 68, 68, 0.16);
  animation: delPulse 2s ease-in-out infinite;
}

.del-icon-circle {
  position: relative;
  width: 52px;
  height: 52px;
  border-radius: 50%;
  background: rgba(239, 68, 68, 0.15);
  border: 1.5px solid rgba(239, 68, 68, 0.45);
  color: #f87171;
  display: flex;
  align-items: center;
  justify-content: center;
}

.del-title {
  margin: 0 0 0.5rem;
  font-size: 1.2rem;
  font-weight: 800;
  color: #f8fafc;
  letter-spacing: -0.01em;
}

.del-message {
  margin: 0 0 1.25rem;
  font-size: 0.88rem;
  line-height: 1.55;
  color: #94a3b8;
}

.del-target-card {
  display: flex;
  align-items: center;
  gap: 0.85rem;
  text-align: left;
  padding: 0.75rem 0.9rem;
  border-radius: 12px;
  background: rgba(2, 6, 23, 0.65);
  border: 1px solid rgba(255, 255, 255, 0.08);
  margin-bottom: 1.5rem;
}

.del-target-thumb {
  width: 44px;
  height: 44px;
  border-radius: 8px;
  object-fit: cover;
  flex-shrink: 0;
  border: 1px solid rgba(255, 255, 255, 0.1);
  background: #0f172a;
}

.del-target-info {
  display: flex;
  flex-direction: column;
  gap: 0.15rem;
  min-width: 0;
}

.del-target-name {
  color: #ffffff;
  font-size: 0.9rem;
  font-weight: 700;
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
}

.del-target-meta {
  color: #94a3b8;
  font-size: 0.76rem;
  font-family: monospace;
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
}

.del-actions {
  display: grid;
  grid-template-columns: 1fr 1.25fr;
  gap: 0.75rem;
}

.del-btn-cancel {
  padding: 0.75rem 1rem;
  border-radius: 10px;
  border: 1px solid rgba(255, 255, 255, 0.12);
  background: rgba(255, 255, 255, 0.05);
  color: #e2e8f0;
  font-size: 0.88rem;
  font-weight: 600;
  cursor: pointer;
  transition: all 0.2s;
}

.del-btn-cancel:hover:not(:disabled) {
  background: rgba(255, 255, 255, 0.1);
  color: #ffffff;
}

.del-btn-confirm {
  display: inline-flex;
  align-items: center;
  justify-content: center;
  gap: 0.45rem;
  padding: 0.75rem 1.1rem;
  border-radius: 10px;
  border: none;
  background: linear-gradient(135deg, #ef4444 0%, #dc2626 100%);
  color: #ffffff;
  font-size: 0.88rem;
  font-weight: 700;
  cursor: pointer;
  box-shadow: 0 6px 20px rgba(239, 68, 68, 0.35);
  transition: all 0.2s;
}

.del-btn-confirm:hover:not(:disabled) {
  background: linear-gradient(135deg, #f87171 0%, #ef4444 100%);
  transform: translateY(-1px);
  box-shadow: 0 8px 24px rgba(239, 68, 68, 0.45);
}

.del-btn-confirm:disabled,
.del-btn-cancel:disabled {
  opacity: 0.65;
  cursor: not-allowed;
}

.del-spinner {
  width: 15px;
  height: 15px;
  border: 2px solid rgba(255, 255, 255, 0.35);
  border-top-color: #ffffff;
  border-radius: 50%;
  animation: delSpin 0.75s linear infinite;
}

@keyframes delSpin {
  to { transform: rotate(360deg); }
}

@keyframes delPulse {
  0%, 100% { transform: scale(1); opacity: 0.6; }
  50% { transform: scale(1.12); opacity: 1; }
}

.delete-modal-fade-enter-active,
.delete-modal-fade-leave-active {
  transition: opacity 0.2s ease;
}

.delete-modal-fade-enter-active .del-modal-card,
.delete-modal-fade-leave-active .del-modal-card {
  transition: transform 0.22s cubic-bezier(0.16, 1, 0.3, 1), opacity 0.2s ease;
}

.delete-modal-fade-enter-from,
.delete-modal-fade-leave-to {
  opacity: 0;
}

.delete-modal-fade-enter-from .del-modal-card,
.delete-modal-fade-leave-to .del-modal-card {
  transform: scale(0.94) translateY(8px);
  opacity: 0;
}
</style>
