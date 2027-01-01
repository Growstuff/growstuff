# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Connecting an app with OAuth' do # rubocop:disable RSpec/DescribeClass
  let(:member) { create(:member) }
  # Its own for each example, as Doorkeeper remembers the documents it has fetched.
  let(:client_id) { "https://assistant.example/#{SecureRandom.hex(8)}" }
  let(:redirect_uri) { 'https://assistant.example/callback' }
  let(:document) { { client_id:, client_name: 'Helper', redirect_uris: [redirect_uri], token_endpoint_auth_method: 'none' } }
  let(:verifier) { SecureRandom.urlsafe_base64(48) }
  let(:resource) { 'https://www.example.com/mcp' }
  let(:authorize_params) do
    { client_id:, redirect_uri:, response_type: 'code', scope: 'mcp:read mcp:write', state: 'abc', resource:,
      code_challenge: Base64.urlsafe_encode64(Digest::SHA256.digest(verifier), padding: false), code_challenge_method: 'S256' }
  end

  before do
    allow(Doorkeeper::HttpFetcher).to receive(:new)
      .and_return(instance_double(Doorkeeper::HttpFetcher, fetch: document.to_json))
  end

  # What the app is sent back with.
  def sent_back
    Rack::Utils.parse_query(URI(response.location).query)
  end

  def allow_app
    post '/oauth/authorize', params: authorize_params
    sent_back['code']
  end

  def exchange(code, code_verifier: verifier)
    post '/oauth/token', params: { grant_type: 'authorization_code', code:, client_id:, redirect_uri:, code_verifier:, resource: }
    response.parsed_body
  end

  def refresh(refresh_token)
    post '/oauth/token', params: { grant_type: 'refresh_token', refresh_token:, client_id: }
    response.parsed_body
  end

  def call_mcp(token)
    message = { jsonrpc: '2.0', id: 1, method: 'tools/call', params: { name: 'list_jobs', arguments: {} } }
    headers = { 'Content-Type' => 'application/json', 'Accept' => 'application/json, text/event-stream',
                'Authorization' => "Bearer #{token}" }
    post('/mcp', params: message.to_json, headers:)
    response
  end

  describe 'finding where to sign in' do
    it 'starts from the MCP endpoint' do
      post '/mcp'
      expect(response.headers['WWW-Authenticate'])
        .to include('resource_metadata="https://www.example.com/.well-known/oauth-protected-resource/mcp"')
    end

    it 'asks for both scopes' do
      post '/mcp'
      expect(response.headers['WWW-Authenticate']).to include('scope="mcp:read mcp:write"')
    end

    it 'names the endpoint and this server' do
      get '/.well-known/oauth-protected-resource/mcp'
      expect(response.parsed_body).to include('resource' => resource, 'authorization_servers' => ['https://www.example.com'])
    end

    it 'names the endpoint by the host it was asked on' do
      get '/.well-known/oauth-protected-resource/mcp', headers: { 'Host' => 'example.com' }
      expect(response.parsed_body).to include('resource' => 'https://example.com/mcp')
    end

    it 'says what this server supports' do
      get '/.well-known/oauth-authorization-server'
      expect(response.parsed_body).to include(
        'issuer' => 'https://www.example.com', 'client_id_metadata_document_supported' => true,
        'code_challenge_methods_supported' => ['S256'], 'token_endpoint_auth_methods_supported' => include('none')
      )
    end
  end

  context 'when not signed in' do
    before { get '/oauth/authorize', params: authorize_params }

    it 'sends them to sign in' do
      expect(response).to redirect_to new_member_session_path
    end

    it 'brings them back after' do
      post member_session_path, params: { member: { login: member.login_name, password: 'password1' } }
      expect(response.location).to include('/oauth/authorize?').and include(CGI.escape(client_id))
    end
  end

  context 'when signed in as an admin' do
    before { sign_in create(:admin_member) }

    it 'refuses to ask' do
      get '/oauth/authorize', params: authorize_params
      expect(response).to redirect_to edit_member_registration_path(anchor: 'apps')
    end

    it 'refuses to connect' do
      expect { post '/oauth/authorize', params: authorize_params }.not_to change(Doorkeeper::AccessGrant, :count)
    end
  end

  context 'when signed in' do
    before { sign_in member }

    describe 'asking' do
      before { get '/oauth/authorize', params: authorize_params }

      it 'names the app' do
        expect(response.parsed_body.at_css('.connect-app-who h2').text).to eq('Helper')
      end

      it 'says which site the app is from' do
        expect(response.parsed_body.at_css('.connect-app-who p').text).to include('assistant.example')
      end

      it 'says what it will be able to do' do
        expect(response.body).to include(I18n.t('mcp:write', scope: 'doorkeeper.scopes'))
      end

      it 'has no warning about this device' do
        expect(response.body).not_to include('alert-warning')
      end

      context 'with an app on their own computer' do
        let(:redirect_uri) { 'http://localhost/callback' }

        it 'warns about it' do
          expect(response.body).to include('alert-warning')
        end
      end

      context "with an address the app's document doesn't list" do
        let(:document) { super().merge(redirect_uris: ['https://assistant.example/other']) }

        it 'is refused' do
          expect(response).to have_http_status(:bad_request)
        end
      end

      context 'without a PKCE challenge' do
        let(:authorize_params) { super().except(:code_challenge, :code_challenge_method) }

        it 'is refused' do
          expect(response).to have_http_status(:bad_request)
        end
      end

      context 'with something other than the MCP endpoint' do
        let(:resource) { 'https://elsewhere.example/mcp' }

        it 'is refused' do
          expect(response).to have_http_status(:bad_request)
        end
      end
    end

    describe 'an app on their own computer, listening on any port' do
      let(:document) { super().merge(redirect_uris: ['http://localhost/callback']) }
      let(:redirect_uri) { 'http://localhost:49152/callback' }

      it 'is sent a code' do
        expect(allow_app).to be_present
      end
    end

    describe 'not allowing it' do
      before { delete '/oauth/authorize', params: authorize_params }

      it 'sends the app back with an error' do
        expect(sent_back).to include('error' => 'access_denied', 'state' => 'abc')
      end
    end

    describe 'allowing it' do
      it 'sends the app back with who answered' do
        allow_app
        expect(sent_back).to include('state' => 'abc', 'iss' => 'https://www.example.com')
      end

      it 'gives the app a token that works on the MCP endpoint' do
        expect(call_mcp(exchange(allow_app)['access_token'])).to have_http_status(:ok)
      end

      it 'gives no token without the right PKCE verifier' do
        expect(exchange(allow_app, code_verifier: SecureRandom.urlsafe_base64(48))).not_to include('access_token')
      end

      it 'gives a token only once for a code' do
        code = allow_app
        exchange(code)
        expect(exchange(code)).to include('error' => 'invalid_grant')
      end
    end

    describe 'refreshing' do
      let!(:first) { exchange(allow_app) }

      it 'gives a new token that works' do
        expect(call_mcp(refresh(first['refresh_token'])['access_token'])).to have_http_status(:ok)
      end

      it 'ends the old refresh token once the new token is used' do
        call_mcp(refresh(first['refresh_token'])['access_token'])
        expect(refresh(first['refresh_token'])).to include('error' => 'invalid_grant')
      end
    end

    describe 'disconnecting' do
      let!(:tokens) { exchange(allow_app) }
      let(:connected_app) { Doorkeeper::Application.find_by(uid: client_id) }

      it 'is offered on the settings page' do
        get edit_member_registration_path
        expect(response.body).to include(oauth_authorized_application_path(connected_app))
      end

      it 'ends the token' do
        delete oauth_authorized_application_path(connected_app)
        expect(call_mcp(tokens['access_token'])).to have_http_status(:unauthorized)
      end

      it 'ends the refresh token' do
        delete oauth_authorized_application_path(connected_app)
        expect(refresh(tokens['refresh_token'])).to include('error' => 'invalid_grant')
      end

      it "leaves another member's connection to the same app" do
        other = create(:oauth_access_token, application: connected_app)
        delete oauth_authorized_application_path(connected_app)
        expect(other.reload).to be_accessible
      end
    end
  end
end
