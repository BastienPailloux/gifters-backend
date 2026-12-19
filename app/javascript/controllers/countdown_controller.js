import { Controller } from "@hotwired/stimulus"

const DAY = 24 * 60 * 60 * 1000

// Days left before a date, computed from the browser's local date (its own
// time zone): the server stays in UTC. See Ruban::CountdownComponent.
export default class extends Controller {
  static targets = ["today", "remaining", "number", "unit"]
  static values = { date: String, locale: String, labels: Object, units: Object }

  connect() {
    const days = this.daysLeft()

    this.element.hidden = days < 0
    if (days < 0) return

    this.todayTarget.hidden = days !== 0
    this.remainingTarget.hidden = days === 0
    this.numberTarget.textContent = days

    const form = new Intl.PluralRules(this.localeValue).select(days) === "one" ? "one" : "other"
    this.unitTarget.textContent = this.unitsValue[form]
    this.element.setAttribute(
      "aria-label",
      days === 0 ? this.labelsValue.today : this.labelsValue[form].replace("%{count}", days)
    )
  }

  daysLeft() {
    const [year, month, day] = this.dateValue.split("-").map(Number)
    const now = new Date()
    const today = Date.UTC(now.getFullYear(), now.getMonth(), now.getDate())

    return Math.round((Date.UTC(year, month - 1, day) - today) / DAY)
  }
}
