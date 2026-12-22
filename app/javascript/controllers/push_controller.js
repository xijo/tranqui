import { Controller } from "@hotwired/stimulus"
import { Turbo } from "@hotwired/turbo-rails"

// Subscribes this device to Web Push and tells the server. The server answers with the refreshed settings section.
export default class extends Controller {
  static targets = ["unsupported", "denied", "subscribe", "unsubscribe"]
  static values = { key: String }

  async connect() {
    if (!("serviceWorker" in navigator && "PushManager" in window && "Notification" in window)) return this.show("unsupported")
    if (Notification.permission === "denied") return this.show("denied")
    const subscription = await this.currentSubscription()
    this.show(subscription ? "unsubscribe" : "subscribe")
  }

  async subscribe() {
    this.busy(true)
    try {
      if ((await Notification.requestPermission()) !== "granted") return this.show("denied")
      const registration = await navigator.serviceWorker.ready
      const subscription = await registration.pushManager.subscribe({ userVisibleOnly: true, applicationServerKey: decodeKey(this.keyValue) })
      const { endpoint, keys } = subscription.toJSON()
      await this.send("POST", { endpoint, keys, time_zone: Intl.DateTimeFormat().resolvedOptions().timeZone })
    } finally {
      this.busy(false)
    }
  }

  async unsubscribe() {
    this.busy(true)
    try {
      const subscription = await this.currentSubscription()
      if (!subscription) return this.show("subscribe")
      await subscription.unsubscribe()
      await this.send("DELETE", { endpoint: subscription.endpoint })
    } finally {
      this.busy(false)
    }
  }

  async currentSubscription() {
    const registration = await navigator.serviceWorker.getRegistration("/")
    return registration?.pushManager.getSubscription()
  }

  async send(method, body) {
    const response = await fetch("/push_subscription", {
      method,
      headers: {
        "Content-Type": "application/json",
        Accept: "text/vnd.turbo-stream.html",
        "X-CSRF-Token": document.querySelector("meta[name=csrf-token]")?.content,
      },
      body: JSON.stringify(body),
    })
    if (response.ok) Turbo.renderStreamMessage(await response.text())
  }

  show(name) {
    for (const target of ["unsupported", "denied", "subscribe", "unsubscribe"]) {
      this[`${target}Target`].hidden = target !== name
    }
  }

  busy(state) {
    this.subscribeTarget.disabled = state
    this.unsubscribeTarget.disabled = state
  }
}

// VAPID keys are URL-safe base64. The Push API wants raw bytes.
function decodeKey(key) {
  const base64 = (key + "=".repeat((4 - (key.length % 4)) % 4)).replace(/-/g, "+").replace(/_/g, "/")
  return Uint8Array.from(atob(base64), (char) => char.charCodeAt(0))
}
