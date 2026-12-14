import { Controller } from "@hotwired/stimulus"

const samples = {
  open_dates: "Thu 2/19, Fri 2/20 (Evening), Thu 2/26",
  open_dates_list: "  Thu Feb 19\n  Fri Feb 20 (Evening)\n  Thu Feb 26",
  open_dates_grouped: "Thu: 2/19, 2/26\nFri: 2/20",
  hold_dates: "Sat 2/21",
  hold_dates_list: "  Sat Feb 21",
  booked_dates: "Sun 2/22 — Alice",
  booked_dates_list: "  Sun Feb 22 — Alice"
}

export default class extends Controller {
  static targets = ["body", "preview", "message"]

  connect() {
    this.render()
  }

  render() {
    let message = this.bodyTarget.value
    for (const [name, sample] of Object.entries(samples)) {
      message = message.replaceAll(`{${name}}`, sample)
    }
    this.messageTarget.textContent = message
    this.previewTarget.hidden = !message.trim()
  }
}
