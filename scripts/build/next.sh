#!/bin/bash
if [[ -n "${FRONTEND_DEV_TOOLS:-}" ]]; then
    DEV_TOOLS="${FRONTEND_DEV_TOOLS}"
elif [[ -t 0 ]]; then
    read -r -p "Add npm dependencies for developer tools? (y/N): " DEV_TOOLS
else
    DEV_TOOLS="n"
fi
if [[ $DEV_TOOLS == 'Y' || $DEV_TOOLS == 'y' ]]; then
    # Set the build argument IMAGETYPE to blank
    IMAGETYPE=''

    # Assign a tag of dev-latest for usecases that mandate development
    TAG='dev-latest'
else
    # Set the build argument IMAGETYPE to --prod
    IMAGETYPE='--prod'

    # Assign a tag of prod-latest for usecases that mandate production
    TAG='prod-latest'
fi

cd codebase/chakra-frontend
yarn install ${IMAGETYPE}
cd ../../

# Copy the yarn.lock file from the codebase into the React Docker folder
cp codebase/chakra-frontend/package.json next/
cp codebase/chakra-frontend/yarn.lock    next/

# Enter the React Docker folder
cd next/

# Build the container from the React folder and tag it
TIMESTAMP=$(date +"%s")

docker build \
    --build-arg IMAGETYPE=${IMAGETYPE} \
    --tag chakra-frontend:${TIMESTAMP} \
    --tag chakra-frontend:${TAG} \
    --tag chakra-frontend:latest \
    .

# Remove the yarn.lock file after it has served its purpose
rm package.json
rm yarn.lock
