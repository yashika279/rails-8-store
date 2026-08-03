import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static values = {
    url: String
  }

  connect() {
 
      console.log("Infinite Scroll Connected")
    
    this.observer = new IntersectionObserver(entries => {
      entries.forEach(entry => {
        if (entry.isIntersecting) {
          fetch(this.urlValue, {
            headers: {
              Accept: "text/vnd.turbo-stream.html"
            }
          })

          this.observer.disconnect()
        }
      })
    })

    this.observer.observe(this.element)
  }
}