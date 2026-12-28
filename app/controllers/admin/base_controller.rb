# The store owner's admin area (/admin). Only this store's admins get in;
# admin accounts live in the tenant's own database, so an admin of one store
# can never see another store's admin area.
module Admin
  class BaseController < ApplicationController
    require_admin
    layout "admin"
  end
end
