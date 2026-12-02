module Portal
  class PoliciesController < BaseController
    def index
      @policies = portal_client.policies
        .shared_for_portal
        .includes(:beneficiaries, :coverages, :installments)
        .order(effective_from: :desc, created_at: :desc)

      @total_protected_cents = @policies.select(&:under_protection?).sum(&:coverage_amount_cents)
    end

    def show
      @policy = portal_client.policies
        .shared_for_portal
        .includes(:beneficiaries, :coverages, :installments)
        .find(params[:id])
    end
  end
end
