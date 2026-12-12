import { Controller } from "@hotwired/stimulus"

// Carrousel d'images en fondu, défilement automatique.
// Pause au survol et au focus ; pas de défilement automatique si l'utilisateur
// a demandé à réduire les animations (les points restent cliquables).
export default class extends Controller {
  static targets = ["slide", "dot"]
  static values = { interval: { type: Number, default: 5000 } }

  connect() {
    this.index = 0
    this.show(0)
    this.reduced = window.matchMedia("(prefers-reduced-motion: reduce)").matches
    this.start()
  }

  disconnect() {
    this.stop()
  }

  start() {
    if (this.reduced || this.slideTargets.length < 2) return
    this.stop()
    this.timer = setInterval(() => this.next(), this.intervalValue)
  }

  stop() {
    if (this.timer) clearInterval(this.timer)
    this.timer = null
  }

  next() {
    this.show((this.index + 1) % this.slideTargets.length)
  }

  go(event) {
    this.show(Number(event.currentTarget.dataset.index))
    this.start()
  }

  show(i) {
    this.index = i
    this.slideTargets.forEach((el, n) => {
      const active = n === i
      el.style.opacity = active ? "1" : "0"
      el.style.zIndex = active ? "1" : "0"
      el.setAttribute("aria-hidden", active ? "false" : "true")
    })
    this.dotTargets.forEach((el, n) => {
      const active = n === i
      el.style.background = active ? "#4f46e5" : "#c7d2fe"
      el.style.width = active ? "22px" : "8px"
      el.setAttribute("aria-current", active ? "true" : "false")
    })
  }
}
