# frozen_string_literal: true

# Never call the live forecast API from a page spec. Client specs pass an
# explicit Faraday test connection; model specs inject their own client.
RSpec.configure do |config|
  config.before do
    allow(OpenMeteoForecastClient).to receive(:new).and_call_original
    allow(OpenMeteoForecastClient).to receive(:new).with(no_args)
      .and_return(instance_double(OpenMeteoForecastClient, daily: []))
  end
end
