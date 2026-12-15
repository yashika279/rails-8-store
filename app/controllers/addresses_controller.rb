class AddressesController < ApplicationController
  before_action :require_authentication

  def index
    # Default first, then newest.
    @addresses = Current.user.addresses.order(Address.arel_table[:default].desc.nulls_last, created_at: :desc)
  end

  def new
    @address = Current.user.addresses.build
  end

  def create
    @address = Current.user.addresses.build(address_params)

    if @address.save
      redirect_to (params[:return_to] == "checkout" ? new_order_path : addresses_path),
                  notice: "Address added successfully"
    else
      render :new, status: :unprocessable_entity
    end
  end

  def edit
    @address = Current.user.addresses.find(params[:id])
  end

  def update
    @address = Current.user.addresses.find(params[:id])

    if @address.update(address_params)
      redirect_to addresses_path,
                  notice: "Address updated successfully"
    else
      render :edit, status: :unprocessable_entity
    end
  end

  def make_default
    address = Current.user.addresses.find(params[:id])
    address.make_default!

    redirect_to (params[:return_to] == "checkout" ? new_order_path : addresses_path),
                notice: "Default address updated to #{address.full_name}, #{address.city}."
  end

  def destroy
    @address = Current.user.addresses.find(params[:id])
    @address.destroy

    redirect_to addresses_path,
                notice: "Address removed"
  end

  private

  def address_params
    params.require(:address).permit(
      :full_name,
      :phone,
      :address_line_1,
      :address_line_2,
      :city,
      :state,
      :postal_code,
      :country,
      :address_type,
      :default
    )
  end
end
