# Nothing in Survive uploads straight to storage from the browser. Rails still routes
# POST /rails/active_storage/direct_uploads by default, which would let anyone with a CSRF
# token (any visitor) create files in the public R2 bucket. Switch it off.
Rails.application.config.to_prepare do
  ActiveStorage::DirectUploadsController.before_action { head :not_found }
end
