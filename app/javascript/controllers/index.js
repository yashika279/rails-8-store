// Import and register all your controllers from the importmap via controllers/**/*_controller
// (infinite_scroll_controller is picked up here too; no manual registration needed)
import { application } from "controllers/application"
import { eagerLoadControllersFrom } from "@hotwired/stimulus-loading"
eagerLoadControllersFrom("controllers", application)
