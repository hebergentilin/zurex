# Stages of one funnel, edited in a modal (the layout's "modal_frame") on the funnel's page.
# With Turbo, a successful change answers with streams that redraw the funnel's stage list and
# board preview, close the modal and show the notice; without it, it redirects to the funnel page.
class Crm::StagesController < ApplicationController
  before_action -> { require_permission!("crm.manage") }
  before_action :set_pipeline, only: %i[new create]
  before_action :set_stage, except: %i[new create]

  def new
    @position = @pipeline.stages.count + 1
    @stage = @pipeline.stages.build(color: "#14B8A6", outcome: "open")
  end

  def create
    @position = requested_position(@pipeline.stages.count + 1)
    @stage = @pipeline.stages.build(stage_params)

    if @stage.save
      @stage.move_to!(@position)
      respond_with_change("Fase \"#{@stage.name}\" adicionada.")
    else
      render :new, status: :unprocessable_entity
    end
  end

  def edit
    @position = @stage.position
  end

  def update
    @position = requested_position(@pipeline.stages.count, default: @stage.position)

    if @stage.update(stage_params)
      @stage.move_to!(@position) if @position != @stage.position
      respond_with_change("Fase \"#{@stage.name}\" atualizada.")
    else
      render :edit, status: :unprocessable_entity
    end
  end

  def confirm_destroy
    @card_count = @pipeline.card_counts.fetch(@stage.id, 0)
  end

  def destroy
    target = @stage.siblings.find_by(id: params[:target_stage_id])

    if @stage.destroy_moving_cards_to!(target)
      moved = target ? " Os cards foram movidos para \"#{target.name}\"." : ""
      respond_with_change("Fase \"#{@stage.name}\" excluída.#{moved}")
    else
      @card_count = @pipeline.card_counts.fetch(@stage.id, 0)
      render :confirm_destroy, status: :unprocessable_entity
    end
  end

  # Drag-and-drop (Stimulus Sortable via request.js) sends crm_stage[position], 1-based, and asks
  # for a turbo stream, which renumbers the rows and the preview.
  def reorder
    @stage.move_to!(params.dig(:crm_stage, :position))

    respond_to do |format|
      format.turbo_stream { render :refresh }
      format.html { redirect_to crm_pipeline_path(@pipeline) }
    end
  end

  private

  def set_pipeline
    @pipeline = CrmPipeline.find_by!(key: params[:pipeline_key])
  end

  def set_stage
    @stage = CrmStage.find(params[:id])
    @pipeline = @stage.pipeline
  end

  def stage_params
    params.require(:crm_stage).permit(:name, :color, :outcome)
  end

  # 1-based; a missing or invalid value keeps the default (the end of the funnel for a new stage).
  def requested_position(last, default: last)
    position = params.dig(:crm_stage, :position).to_i
    position.between?(1, last) ? position : default
  end

  def respond_with_change(message)
    respond_to do |format|
      format.turbo_stream do
        flash.now[:notice] = message
        render :refresh
      end
      format.html { redirect_to crm_pipeline_path(@pipeline), notice: message }
    end
  end
end
