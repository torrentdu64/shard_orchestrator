class ApplicationController < ActionController::Base
  # Only allow modern browsers supporting webp images, web push, badges, import maps, CSS nesting, and CSS :has.
  allow_browser versions: :modern

  # Changes to the importmap will invalidate the etag for HTML responses
  stale_when_importmap_changes
   before_action :set_tenant
   protect_from_forgery with: :null_session

  attr_reader :current_tenant

  private

  def set_tenant
    slug = request.headers["X-Tenant"].presence || request.subdomain.presence
    return if slug.blank?

    registry = TenantRegistry.ready.find_by(slug: slug)
    return render json: { error: "unknown tenant: #{slug}" }, status: :not_found unless registry

    @current_tenant = slug
  end

  def with_current_tenant(&block)
    raise "no tenant set" if @current_tenant.blank?
    ApplicationRecord.with_tenant(@current_tenant, &block)
  end
end
