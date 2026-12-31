# frozen_string_literal: true

# The member's plantings as the record harvest and save seeds dialogs list
# them. The page asks for them when one is first opened (see RecordDialog.jsx).
class PlantingPickersController < ApplicationController
  before_action :authenticate_member!

  def show
    render json: helpers.planting_picker_props(MemberDashboard.new(current_member))
  end
end
