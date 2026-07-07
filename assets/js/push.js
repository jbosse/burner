// Web push subscription hook. Attached to the enable-notifications button;
// reports state up to the LiveView and performs the permission/subscribe flow.

function urlBase64ToUint8Array(base64String) {
  const padding = "=".repeat((4 - (base64String.length % 4)) % 4)
  const base64 = (base64String + padding).replace(/-/g, "+").replace(/_/g, "/")
  const raw = window.atob(base64)
  return Uint8Array.from([...raw].map((c) => c.charCodeAt(0)))
}

export const PushSubscribe = {
  async mounted() {
    if (!("serviceWorker" in navigator) || !("PushManager" in window)) {
      this.pushEvent("push_status", {status: "unsupported"})
      return
    }

    const registration = await navigator.serviceWorker.register("/sw.js")
    const existing = await registration.pushManager.getSubscription()
    if (existing) {
      // Re-sync in case the server lost it
      this.pushEvent("push_subscribed", existing.toJSON())
    }

    this.el.addEventListener("click", () => this.subscribe(registration))
  },

  async subscribe(registration) {
    try {
      const permission = await Notification.requestPermission()
      if (permission !== "granted") {
        this.pushEvent("push_status", {status: "denied"})
        return
      }

      const subscription = await registration.pushManager.subscribe({
        userVisibleOnly: true,
        applicationServerKey: urlBase64ToUint8Array(this.el.dataset.vapidKey),
      })

      this.pushEvent("push_subscribed", subscription.toJSON())
    } catch (error) {
      console.error("push subscribe failed", error)
      this.pushEvent("push_status", {status: "error"})
    }
  },
}
