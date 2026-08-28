module Admin
  # Curated collections — "Berlin, pre-seed", "Accelerators and programmes".
  #
  # The database answers "which investors exist"; a filter UI answers that too,
  # but only if you already know what to filter for. A list answers "where would
  # I start", which is the question a founder raising for the first time
  # actually has.
  #
  # Admin-only, and deliberately not audited. Every other action in the admin
  # namespace touches somebody's content or standing and so writes an immutable
  # entry; grouping published firms under a heading does neither, and logging it
  # would only make the audit log harder to read for the decisions that matter.
  class InvestorListsController < ApplicationController
    before_action :require_moderator
    before_action :load_list, except: :create

    def create
      list = InvestorList.new(list_params)
      list.curated_by = current_person
      list.state = "draft"

      if list.save
        redirect_to admin_investors_path, notice: "List created. Add investors, then publish it."
      else
        redirect_to admin_investors_path, alert: list.errors.full_messages.to_sentence
      end
    end

    def update
      if @list.update(list_params)
        redirect_to admin_investors_path, notice: "#{@list.title} updated."
      else
        redirect_to admin_investors_path, alert: @list.errors.full_messages.to_sentence
      end
    end

    def destroy
      @list.destroy!

      redirect_to admin_investors_path, notice: "List removed. No investor or rating was touched."
    end

    def add_investor
      investor = Investor.listed.find_by(id: params[:investor_id]) ||
        Investor.listed.find_by(slug: params[:investor_id])

      return redirect_to admin_investors_path, alert: "No published investor with that name." if investor.nil?

      @list.add!(investor, note: params[:note].presence)

      redirect_to admin_investors_path, notice: "#{investor.name} added to #{@list.title}."
    end

    def remove_investor
      @list.entries.where(investor_id: params[:investor_id]).destroy_all

      redirect_to admin_investors_path, notice: "Removed from #{@list.title}."
    end

    private

    def load_list
      @list = InvestorList.find_by(id: params[:id])

      render_not_found if @list.nil?
    end

    def require_moderator
      return if current_person&.moderator?

      render_not_found
    end

    def render_not_found
      render inertia: "Errors/NotFound", props: {}, status: :not_found
    end

    def list_params
      params.expect(investor_list: [ :title, :description, :state ]).tap do |permitted|
        # Draft or published, and nothing else. An ABSENT key is left absent
        # rather than defaulted — otherwise renaming a published list would
        # quietly unpublish it, which is the same trap the rating state fell
        # into.
        next unless permitted.key?(:state)

        permitted[:state] = "draft" unless permitted[:state].in?(InvestorList::STATES)
      end
    end
  end
end
