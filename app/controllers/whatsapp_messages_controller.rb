class WhatsappMessagesController < ApplicationController
  def preview
    @client = current_user.clients.find(params[:client_id])
    @policy = params[:policy_id].present? ? current_user.policies.find(params[:policy_id]) : @client.policies.reject(&:cancelled?).first
    @installment = params[:installment_id].present? && @policy ? @policy.installments.find_by(id: params[:installment_id]) : nil
    @template_key = params[:template].presence || "coverage_review"

    @rendered = Messaging::WhatsappTemplateRenderer.call(
      template_key: @template_key,
      client: @client,
      user: current_user,
      policy: @policy,
      installment: @installment,
      gap_cents: params[:gap_cents].presence&.to_i
    )
  end

  def log_sent
    @policy = current_user.policies.find(params[:policy_id])
    template_label = Messaging::WhatsappTemplateRenderer::TEMPLATES.fetch(params[:template].to_s, "WhatsApp")
    @note = @policy.policy_notes.create!(
      user: current_user,
      kind: "whatsapp",
      body: "Mensagem de #{template_label.downcase} preparada/enviada via WhatsApp para #{@policy.client.name}."
    )

    respond_to do |format|
      format.turbo_stream
      format.html { redirect_back fallback_location: policy_path(@policy), notice: "Contato via WhatsApp registrado no histórico." }
    end
  end
end
