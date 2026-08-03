// Import and register all your controllers from the importmap via controllers/**/*_controller
import { application } from "controllers/application"
import { eagerLoadControllersFrom } from "@hotwired/stimulus-loading"
import InfiniteScrollController from "./infinite_scroll_controller"

application.register(
  "infinite-scroll",
  InfiniteScrollController
)
eagerLoadControllersFrom("controllers", application)
