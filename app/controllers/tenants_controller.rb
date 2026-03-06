# app/controllers/tenants_controller.rb
class TenantsController < ApplicationController
  # REMOVE this line entirely:
  # skip_before_action :set_tenant, only: [ :create ]

  # Instead override set_tenant just for this controller
  before_action :set_tenant, except: [ :create, :show ]

  # POST /tenants
  def create
    result = CreateTenantService.new(tenant_params[:slug]).call

    if result.is_a?(TenantRegistry)
      render json: {
        status:  result.status,
        slug:    result.slug,
        message: "tenant is being provisioned"
      }, status: :accepted
    else
      render json: result, status: :unprocessable_entity
    end
  end

  # GET /tenants/:id
  def show
    registry = TenantRegistry.find_by(slug: params[:id])
    return render json: { error: "not found" }, status: :not_found unless registry

    render json: {
      slug:       registry.slug,
      status:     registry.status,
      db_host:    registry.db_host,
      db_name:    registry.db_name,
      created_at: registry.created_at
    }
  end

  private

  def tenant_params
    params.require(:tenant).permit(:slug)
  end
end
