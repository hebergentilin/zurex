module Policies
  class InstallmentGenerator
    def self.call(policy, reference_date: Date.current)
      new(policy, reference_date: reference_date).call
    end

    def initialize(policy, reference_date: Date.current)
      @policy = policy
      @reference_date = reference_date
    end

    def call
      return [] if skip_generation?

      schedule_dates = build_schedule_dates
      existing_by_number = @policy.installments.index_by(&:number)

      ActiveRecord::Base.transaction do
        schedule_dates.each_with_index do |due_date, idx|
          number = idx + 1
          installment = existing_by_number[number]

          if installment
            next if installment.paid?

            installment.update!(
              due_date: due_date,
              amount_cents: @policy.installment_amount_cents,
              status: due_date < @reference_date ? "overdue" : "pending"
            )
          else
            @policy.installments.create!(
              number: number,
              due_date: due_date,
              amount_cents: @policy.installment_amount_cents,
              status: due_date < @reference_date ? "overdue" : "pending"
            )
          end
        end

        @policy.installments
          .where("number > ?", schedule_dates.size)
          .where.not(status: "paid")
          .destroy_all
      end

      @policy.installments.reload
      Policies::StatusSynchronizer.call(@policy, reference_date: @reference_date)
      @policy.installments
    end

    private

    def skip_generation?
      @policy.proposal? ||
        @policy.cancelled? ||
        @policy.effective_from.blank? ||
        @policy.installment_amount_cents.to_i <= 0
    end

    def build_schedule_dates
      start_date = @policy.effective_from
      end_date = @policy.effective_until.presence || (start_date + 1.year)
      step_months = @policy.frequency_months

      dates = []
      index = 0
      loop do
        due_date = start_date.advance(months: index * step_months)
        break if index.positive? && due_date >= end_date
        break if index >= 120 # safety cap (10 years monthly)

        dates << due_date
        index += 1
      end

      dates
    end
  end
end
